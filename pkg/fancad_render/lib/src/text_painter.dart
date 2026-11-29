import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fancad_core/fancad_core.dart';
import 'package:flutter/painting.dart';

import 'batch.dart';
import 'device_space.dart';
import 'drawing_font.dart';
import 'text_cache.dart';

/// Paints a [TextItem] as a paragraph.
///
/// The live canvas sends most labels through [TextAtlas]; this is the fallback
/// for a run the atlas cannot hold (an underline, a shear, a reversed run) and
/// the only path a plot takes when it needs exact text layout rather than the
/// height band a moving camera uses.
class TextRunPainter {
  TextRunPainter({required this.paragraphs, String? fontFamily})
    : fontFamily = fontFamily ?? const DrawingFontMap().latinFallback;

  final ParagraphCache paragraphs;

  /// Last-resort face when a [TextItem] has no resolved family.
  final String fontFamily;

  ({ui.Paragraph paragraph, double scale, double dx, double dy, double span})
  _layout(TextItem item, {bool exactText = false}) {
    final (:paragraph, :scale) = exactText
        ? (
            paragraph: paragraphs.obtain(item, fontFamily: fontFamily),
            scale: 1.0,
          )
        : paragraphs.obtainBanded(item, fontFamily: fontFamily);
    final span = item.wrapWidth > 0
        ? item.wrapWidth
        : paragraph.maxIntrinsicWidth * scale;
    final width = span * item.widthFactor;
    final height = paragraph.height * scale;
    final baseline = paragraph.alphabeticBaseline * scale;

    // DWG anchors TEXT on the baseline and MTEXT on a box corner. A
    // paragraph is painted from its top-left, so the two tables differ:
    // a top attachment must stay at dy = 0, not jump up by a line.
    final dx = switch (item.hAlign) {
      1 || 4 || 5 => -width / 2,
      2 => -width,
      _ => 0.0,
    };
    final dy = item.boxAnchor
        ? switch (item.vAlign) {
            2 => -height / 2,
            0 || 1 => -height,
            _ => 0.0,
          }
        : switch (item.vAlign) {
            3 => 0.0,
            2 => -baseline / 2,
            1 => -height,
            _ => -baseline,
          };

    return (paragraph: paragraph, scale: scale, dx: dx, dy: dy, span: span);
  }

  static const _measureHeight = 64.0;

  TextItem _modelItem(TextGeometry geometry) {
    final units = _measureHeight / geometry.height;
    final pixels = PixelSpace(scale: units, originX: 0, originY: 0, dpr: 1);
    return TextItem.project(
      geometry,
      pixels,
      color: const Color(0xFFFFFFFF),
      fontFamily: const DrawingFontMap().resolve(
        styleFont: geometry.fontFamily,
        text: geometry.text,
      ),
    );
  }

  Vec2 modelBaseline(TextGeometry geometry) {
    final (:paragraph, :scale, :dx, :dy, span: _) = _layout(
      _modelItem(geometry),
      exactText: true,
    );
    final baseline = paragraph.alphabeticBaseline * scale;
    final units = _measureHeight / geometry.height;
    return Vec2(
      (dx + math.tan(geometry.obliqueAngle) * baseline) / units,
      (dy + baseline) / units,
    );
  }

  Bounds2 modelBounds(TextGeometry geometry) {
    if (geometry.text.isEmpty ||
        !geometry.height.isFinite ||
        geometry.height <= 0 ||
        geometry.widthFactor <= 0) {
      return const Bounds2.empty();
    }
    final units = _measureHeight / geometry.height;
    final item = _modelItem(geometry);
    final (:paragraph, :scale, :dx, :dy, :span) = _layout(item);
    final shear = math.tan(item.obliqueAngle);
    var bounds = const Bounds2.empty();
    for (final vertical in [0.0, paragraph.height * scale]) {
      for (final horizontal in [0.0, span * item.widthFactor]) {
        final screenX = dx + horizontal + shear * vertical;
        final screenY = dy + vertical;
        final local = Vec2(
          (item.backwards ? -screenX : screenX) / units,
          (item.upsideDown ? screenY : -screenY) / units,
        );
        final world = geometry.origin + local.rotated(geometry.rotation);
        bounds = bounds.expandToInclude(world.x, world.y);
      }
    }
    return bounds;
  }

  void paint(
    ui.Canvas canvas,
    TextItem item,
    double dpr, {
    bool exactText = false,
  }) {
    final (:paragraph, :scale, :dx, :dy, :span) = _layout(
      item,
      exactText: exactText,
    );
    canvas.save();
    canvas.translate(item.origin.dx, item.origin.dy);
    if (item.rotation != 0) canvas.rotate(item.rotation);
    if (item.backwards || item.upsideDown) {
      canvas.scale(item.backwards ? -1 : 1, item.upsideDown ? -1 : 1);
    }
    canvas.translate(dx, dy);
    if (item.obliqueAngle.abs() > 1e-9) {
      final shear = math.tan(item.obliqueAngle);
      canvas.transform(
        Float64List.fromList([
          1,
          0,
          0,
          0,
          shear,
          1,
          0,
          0,
          0,
          0,
          1,
          0,
          0,
          0,
          0,
          1,
        ]),
      );
    }
    if ((item.widthFactor - 1).abs() > 1e-9) {
      canvas.scale(item.widthFactor, 1);
    }
    if (scale != 1) {
      canvas.save();
      canvas.scale(scale);
      canvas.drawParagraph(paragraph, ui.Offset.zero);
      canvas.restore();
    } else {
      canvas.drawParagraph(paragraph, ui.Offset.zero);
    }
    if (item.underline || item.overline || item.strike) {
      final baseline = paragraph.alphabeticBaseline * scale;
      final decorationSpan = item.wrapWidth > 0
          ? span / item.widthFactor
          : span;
      final stroke = Paint()
        ..color = item.color
        ..strokeWidth = math.max(dpr, item.pixelHeight * 0.06)
        ..style = PaintingStyle.stroke;
      if (item.underline) {
        canvas.drawLine(
          ui.Offset(0, baseline + dpr),
          ui.Offset(decorationSpan, baseline + dpr),
          stroke,
        );
      }
      if (item.overline) {
        canvas.drawLine(ui.Offset.zero, ui.Offset(decorationSpan, 0), stroke);
      }
      if (item.strike) {
        canvas.drawLine(
          ui.Offset(0, baseline * 0.55),
          ui.Offset(decorationSpan, baseline * 0.55),
          stroke,
        );
      }
    }
    canvas.restore();
  }
}
