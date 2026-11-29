import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fancad_core/fancad_core.dart';
import 'package:flutter/painting.dart';

import 'palette.dart';
import 'text_cache.dart';
import 'viewport.dart';
import 'world_scene.dart';

/// Long edge of a raster plot, in pixels.
const int plotImageLongEdge = 2048;

/// Paints [frame] with [layers] and returns a PNG.
///
/// Omit [canvas] for a white-paper plot. Pass the on-screen canvas colour
/// when the picture is a screenshot, so ACI 7 stays the colour the user sees.
/// The same window and layer set a vector plot uses. No grid, no chrome.
///
/// When [layout] has a page rotation or a custom placement, the PNG is the
/// sheet a plotter would print: same page size, scale, offset and twist the
/// SVG and PDF writers apply.
Future<Uint8List> renderPlotPng({
  required CadDocument document,
  required Bounds2 frame,
  required Set<String> layers,
  ShxFontTable shxFonts = const ShxFontTable(),
  int longEdge = plotImageLongEdge,
  Color? canvas,
  Layout? layout,
}) async {
  final palette = canvas == null
      ? AciPalette.light
      : AciPalette(background: canvas);
  final target = layout;
  final page = target == null || !_isPlaced(target)
      ? null
      : _PlotPage.of(target, frame, longEdge);
  final size = page == null
      ? plotPixelSize(frame, longEdge)
      : Size(page.width, page.height);
  final viewport =
      page?.viewport ??
      CadViewport.fit(frame, size, margin: 0, devicePixelRatio: 1);
  final paragraphs = ParagraphCache();
  final scene =
      WorldSceneBuilder(
        palette: palette,
        shxFonts: shxFonts,
        paragraphs: paragraphs,
        mode: SceneMode.raster,
      ).build(
        document,
        viewport,
        onlyLayers: layers,
        plotLayers: true,
        detail: 1,
        buildBounds: page == null ? viewport.visibleBounds : frame,
        layout: target,
      );
  final recorder = ui.PictureRecorder();
  final output = Canvas(recorder);
  final bounds = Offset.zero & size;
  output
    ..drawRect(bounds, Paint()..color = palette.background)
    ..save()
    ..clipRect(bounds);
  if (page != null) _applyPagePlacement(output, page);
  if (scene != null) {
    final painter = WorldScenePainter(paragraphs: paragraphs);
    try {
      // A plot is one shot: no quick-text boxes and no cap on the labels the
      // way a moving camera caps them.
      painter.paint(
        output,
        scene,
        viewport,
        textPixels: 0,
        maxTextDraws: 1 << 30,
        alignToPixels: true,
        exactText: true,
      );
    } finally {
      painter.dispose();
    }
  }
  output.restore();
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.width.round(), size.height.round());
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) {
      throw StateError('The plot image could not be encoded.');
    }
    return data.buffer.asUint8List();
  } finally {
    image.dispose();
    picture.dispose();
  }
}

/// A plot is placed on the sheet only when the layout asks for it.
bool _isPlaced(Layout layout) =>
    layout.hasCustomPlotPlacement ||
    Layout.normalizePlotRotation(layout.plotRotation) != 0;

/// Rotation, placement and pixel size of a plotted sheet.
///
/// Mirrors the transform stack the SVG writer emits, so a PNG and an SVG of
/// the same layout put the same drawing point on the same spot of the page.
class _PlotPage {
  const _PlotPage({
    required this.viewport,
    required this.width,
    required this.height,
    required this.pixelsPerMillimetre,
    required this.viewX,
    required this.viewY,
    required this.frameHeight,
    required this.plotScale,
    required this.rotation,
    required this.offsetX,
    required this.offsetY,
    required this.centerX,
    required this.centerY,
  });

  factory _PlotPage.of(Layout layout, Bounds2 frame, int longEdge) {
    final sheetWidth = layout.paperWidth > 0 ? layout.paperWidth : 297.0;
    final sheetHeight = layout.paperHeight > 0 ? layout.paperHeight : 210.0;
    // The SVG only names a sheet when the layout has a custom placement; a
    // rotation-only plot keeps the window's own size.
    final useSheet = layout.hasCustomPlotPlacement;
    final width = useSheet
        ? sheetWidth
        : (frame.width == 0 ? 297.0 : frame.width);
    final height = useSheet
        ? sheetHeight
        : (frame.height == 0 ? 210.0 : frame.height);
    final rotation = Layout.normalizePlotRotation(layout.plotRotation);
    final swap = rotation == 90 || rotation == 270;
    final pageWidth = swap ? height : width;
    final pageHeight = swap ? width : height;

    var scale = layout.plotFit
        ? math.min(
            sheetWidth / _plottedLength(frame.width),
            sheetHeight / _plottedLength(frame.height),
          )
        : layout.plotScale;
    if (!scale.isFinite || scale <= 0) scale = 1;

    final pixelsPerMm = longEdge.toDouble() / math.max(pageWidth, pageHeight);
    final originX = useSheet ? 0.0 : frame.minX;
    final originY = useSheet ? 0.0 : frame.minY;
    final cx = originX + width / 2;
    final cy = -(originY + height) + height / 2;
    final viewX = swap ? cx - pageWidth / 2 : originX;
    final viewY = swap ? cy - pageHeight / 2 : -(originY + height);

    final contentScale = scale * pixelsPerMm;
    return _PlotPage(
      viewport: CadViewport(
        center: frame.center,
        scale: contentScale,
        size: Size(frame.width * contentScale, frame.height * contentScale),
        devicePixelRatio: 1,
      ),
      width: math.max(1, (pageWidth * pixelsPerMm).roundToDouble()),
      height: math.max(1, (pageHeight * pixelsPerMm).roundToDouble()),
      pixelsPerMillimetre: pixelsPerMm,
      viewX: viewX,
      viewY: viewY,
      frameHeight: frame.height,
      plotScale: scale,
      rotation: rotation,
      offsetX: layout.plotOffsetX,
      offsetY: layout.plotOffsetY,
      centerX: cx,
      centerY: cy,
    );
  }

  final CadViewport viewport;
  final double width;
  final double height;

  /// Pixels per plotted millimetre.
  final double pixelsPerMillimetre;

  /// SVG user-space window origin, and the rotation centre, in millimetres.
  final double viewX;
  final double viewY;

  /// Height of the plotted window, in drawing units.
  ///
  /// The painter's local pixels count y down from the window's top; the SVG
  /// body counts y up as a negative value. Scaling that window (a fit or a
  /// plot scale) has to be undone before the offset is applied.
  final double frameHeight;

  /// Drawing units per plotted millimetre, before the page's pixel density.
  final double plotScale;
  final int rotation;
  final double offsetX;
  final double offsetY;
  final double centerX;
  final double centerY;

  /// The vector writer substitutes a unit window for a degenerate frame; do
  /// the same so a fit plot cannot divide by zero.
  static double _plottedLength(double value) => value <= 1e-12 ? 1.0 : value;
}

/// Applies the page transform around the content the painter draws.
///
/// Same order as the SVG: the window shift is outermost, then the twist about
/// the page centre, then the placement inside it. The last shift converts the
/// painter's y-down local pixels into the SVG body's negative-y drawing space.
void _applyPagePlacement(ui.Canvas canvas, _PlotPage page) {
  final k = page.pixelsPerMillimetre;
  // Whole-pixel shifts keep the aligned linework on the page's pixel grid.
  canvas.translate(
    (-page.viewX * k).roundToDouble(),
    (-page.viewY * k).roundToDouble(),
  );
  if (page.rotation != 0) {
    final cx = (page.centerX * k).roundToDouble();
    final cy = (page.centerY * k).roundToDouble();
    canvas.translate(cx, cy);
    canvas.rotate(-page.rotation * math.pi / 180);
    canvas.translate(-cx, -cy);
  }
  canvas.translate(
    (page.offsetX * k).roundToDouble(),
    (-(page.plotScale * page.frameHeight + page.offsetY) * k).roundToDouble(),
  );
}

/// Pixel size whose longer side is [longEdge], matching [frame]'s aspect.
Size plotPixelSize(Bounds2 frame, int longEdge) {
  final width = frame.width <= 1e-9 ? 1.0 : frame.width;
  final height = frame.height <= 1e-9 ? 1.0 : frame.height;
  final edge = longEdge.toDouble();
  if (width >= height) {
    return Size(edge, math.max(1, (edge * height / width).roundToDouble()));
  }
  return Size(math.max(1, (edge * width / height).roundToDouble()), edge);
}
