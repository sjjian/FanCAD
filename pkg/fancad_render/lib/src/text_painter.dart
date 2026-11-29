import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'batch.dart';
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

  void paint(
    ui.Canvas canvas,
    TextItem item,
    double dpr, {
    bool exactText = false,
  }) {
    final (:paragraph, :scale) = exactText
        ? (
            paragraph: paragraphs.obtain(item, fontFamily: fontFamily),
            scale: 1.0,
          )
        : paragraphs.obtainBanded(item, fontFamily: fontFamily);
    final width =
        (item.wrapWidth > 0
            ? item.wrapWidth
            : paragraph.maxIntrinsicWidth * scale) *
        item.widthFactor;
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
      final span = item.wrapWidth > 0
          ? item.wrapWidth / item.widthFactor
          : paragraph.maxIntrinsicWidth * scale;
      final stroke = Paint()
        ..color = item.color
        ..strokeWidth = math.max(dpr, item.pixelHeight * 0.06)
        ..style = PaintingStyle.stroke;
      if (item.underline) {
        canvas.drawLine(
          ui.Offset(0, baseline + dpr),
          ui.Offset(span, baseline + dpr),
          stroke,
        );
      }
      if (item.overline) {
        canvas.drawLine(ui.Offset.zero, ui.Offset(span, 0), stroke);
      }
      if (item.strike) {
        canvas.drawLine(
          ui.Offset(0, baseline * 0.55),
          ui.Offset(span, baseline * 0.55),
          stroke,
        );
      }
    }
    canvas.restore();
  }
}
