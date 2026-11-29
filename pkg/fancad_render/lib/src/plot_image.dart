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
Future<Uint8List> renderPlotPng({
  required CadDocument document,
  required Bounds2 frame,
  required Set<String> layers,
  ShxFontTable shxFonts = const ShxFontTable(),
  int longEdge = plotImageLongEdge,
  Color? canvas,
  Layout? layout,
}) async {
  final size = plotPixelSize(frame, longEdge);
  final viewport = CadViewport.fit(frame, size, margin: 0, devicePixelRatio: 1);
  final palette = canvas == null
      ? AciPalette.light
      : AciPalette(background: canvas);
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
        buildBounds: viewport.visibleBounds,
        layout: layout,
      );
  final recorder = ui.PictureRecorder();
  final output = Canvas(recorder);
  final bounds = Offset.zero & size;
  output
    ..drawRect(bounds, Paint()..color = palette.background)
    ..save()
    ..clipRect(bounds);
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
