import 'dart:convert';
import 'dart:io' show zlib;
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fancad_core/fancad_core.dart';

import 'batch.dart';
import 'device_space.dart';
import 'drawing_font.dart';
import 'palette.dart';
import 'text_cache.dart';
import 'text_painter.dart';
import 'viewport.dart';
import 'world_scene.dart';

/// Renders a layout to a print file.
///
/// SVG and PDF share the same walk; only the sink changes. Neither format
/// needs a native library, so a machine without a plotter driver can still
/// produce a sheet another tool can open.
class Plotter {
  const Plotter();

  String toSvg(
    CadDocument document, {
    Layout? layout,
    Bounds2? window,
    Set<String>? layers,
    double strokeWidth = 0.25,
    ShxFontTable shxFonts = const ShxFontTable(),
  }) {
    final sink = _SvgSink(strokeWidth: strokeWidth);
    return sink.finish(
      _paintScene(
        document,
        sink,
        layout: layout,
        window: window,
        layers: layers,
        shxFonts: shxFonts,
      ),
    );
  }

  /// Vector PDF of the active (or given) layout. Paper size is the MediaBox;
  /// viewports are pre-clipped to their paper window, matching the SVG.
  Future<Uint8List> toPdf(
    CadDocument document, {
    Layout? layout,
    Bounds2? window,
    Set<String>? layers,
    double strokeWidth = 0.25,
    ShxFontTable shxFonts = const ShxFontTable(),
  }) {
    final sink = _PdfSink(strokeWidth: strokeWidth);
    return sink.finish(
      _paintScene(
        document,
        sink,
        layout: layout,
        window: window,
        layers: layers,
        shxFonts: shxFonts,
      ),
    );
  }

  /// The sheet this plot will cover.
  ///
  /// [window] replaces the layout's stored plot window for this call. Model
  /// space grows by a small margin; a paper tab stays on the sheet.
  static Bounds2 frame(
    CadDocument document, {
    Layout? layout,
    Bounds2? window,
  }) {
    final target = layout ?? document.activeLayout;
    final box =
        window ??
        target.plotWindow ??
        (target.isModelSpace
            ? document.extents
            : Bounds2(0, 0, target.paperWidth, target.paperHeight));
    if (box.isEmpty) return const Bounds2(0, 0, 297, 210);
    if (target.isModelSpace) return box.inflated(box.diagonal * 0.02);
    return box;
  }

  Bounds2 _paintScene(
    CadDocument document,
    _PlotSink sink, {
    Layout? layout,
    Bounds2? window,
    Set<String>? layers,
    ShxFontTable shxFonts = const ShxFontTable(),
  }) {
    final target = layout ?? document.activeLayout;
    sink.plotRotation = target.plotRotation;
    if (target.hasCustomPlotPlacement) {
      sink.sheetWidth = target.paperWidth <= 0 ? 297 : target.paperWidth;
      sink.sheetHeight = target.paperHeight <= 0 ? 210 : target.paperHeight;
      sink.plotOffsetX = target.plotOffsetX;
      sink.plotOffsetY = target.plotOffsetY;
    }
    final padded = frame(document, layout: target, window: window);
    final buildBox = padded.width <= 1e-9 || padded.height <= 1e-9
        ? padded.inflated(1)
        : padded;

    // The vector writer shares the retained scene with the canvas and PNG. A
    // half-pixel chord at the plot scale keeps curves as smooth as the old
    // projected builder; no simplification keeps the vector geometry exact.
    final tolerance = buildBox.diagonal / 2000;
    final scale = 0.5 / (tolerance <= 0 ? 1e-9 : tolerance);
    final reference = CadViewport(
      center: buildBox.center,
      scale: scale,
      size: ui.Size(buildBox.width * scale, buildBox.height * scale),
    );
    final scene =
        WorldSceneBuilder(
          palette: AciPalette.light,
          shxFonts: shxFonts,
          simplifyPixels: 0,
          mode: SceneMode.vector,
        ).build(
          document,
          reference,
          onlyLayers: layers,
          plotLayers: true,
          detail: 1,
          buildBounds: buildBox,
          layout: target,
        );

    if (scene != null) _emitScene(sink, scene, target);

    if (target.hasCustomPlotPlacement) {
      final cw = padded.width <= 1e-12 ? 1.0 : padded.width;
      final ch = padded.height <= 1e-12 ? 1.0 : padded.height;
      final sheetW = sink.sheetWidth ?? 297;
      final sheetH = sink.sheetHeight ?? 210;
      var scale = target.plotFit
          ? (sheetW / cw < sheetH / ch ? sheetW / cw : sheetH / ch)
          : target.plotScale;
      if (scale <= 0 || !scale.isFinite) scale = 1;
      sink.plotScale = scale;
    }
    return padded;
  }

  void _emitScene(_PlotSink sink, WorldScene scene, Layout target) {
    final origin = scene.origin;

    // Consecutive primitives that share a clip are written into one group.
    // Labels are emitted in a run, so a sheet of them needs one `clipPath`,
    // not one per run of glyphs.
    Bounds2? activeClip;
    var clipOpen = false;
    void enterClip(Bounds2? clip) {
      if (clipOpen && clip == activeClip) return;
      if (clipOpen) {
        sink.endClip();
        clipOpen = false;
      }
      activeClip = clip;
      if (clip != null) {
        sink.beginClip(clip);
        clipOpen = true;
      }
    }

    void closeClip() {
      if (!clipOpen) return;
      sink.endClip();
      clipOpen = false;
    }

    for (final pass in scene.passes) {
      for (final item in pass.items) {
        switch (item) {
          case WorldImageItem(:final geometry, :final clip):
            enterClip(clip);
            sink.image(geometry, ResolvedStyle.fallback);
          case WorldFillBatch(:final key, :final rings):
            if (rings.isEmpty) break;
            final offset = [
              for (final ring in rings) _offsetRing(ring, origin),
            ];
            enterClip(key.clip);
            sink.fill(
              offset.first,
              _styleForColor(key.color),
              holes: offset.skip(1).toList(growable: false),
            );
          case WorldLineBatch(:final key, :final pattern):
            final buffer = pattern != null && item.dashed.isNotEmpty
                ? item.dashed
                : item.solid;
            if (buffer.isEmpty) break;
            enterClip(null);
            sink.lineSegments(
              _offsetSegments(buffer.view, origin),
              _styleForColor(key.color),
            );
          case WorldPointBatch(:final key):
            enterClip(null);
            final style = _styleForColor(key.color);
            final xy = item.points.view;
            for (var i = 0; i + 1 < xy.length; i += 2) {
              sink.point(xy[i] + origin.x, xy[i + 1] + origin.y, style);
            }
        }
      }
    }
    // The painter draws every label after the geometry, because the text atlas
    // batches runs by page. The vector writer has to do the same or a PNG and
    // an SVG of one sheet would stack text differently.
    for (final pass in scene.passes) {
      for (final text in pass.texts) {
        enterClip(text.clip);
        sink.text(text.geometry, _styleForColor(text.color));
      }
    }
    closeClip();
    if (!target.isModelSpace) {
      for (final viewport in target.viewports) {
        if (!viewport.isOn) continue;
        sink.frame(viewport.paperBounds);
      }
    }
  }

  static ResolvedStyle _styleForColor(ui.Color color) => ResolvedStyle(
    layer: '0',
    color: CadColor.rgb(color.toARGB32() & 0xFFFFFF),
    lineType: 'Continuous',
    lineWeight: 0,
  );

  static Float64List _offsetSegments(Float32List xy, Vec2 origin) {
    final out = Float64List(xy.length);
    for (var i = 0; i < xy.length; i += 2) {
      out[i] = xy[i] + origin.x;
      out[i + 1] = xy[i + 1] + origin.y;
    }
    return out;
  }

  static Float64List _offsetRing(Float64List xy, Vec2 origin) {
    final out = Float64List(xy.length);
    for (var i = 0; i < xy.length; i += 2) {
      out[i] = xy[i] + origin.x;
      out[i + 1] = xy[i + 1] + origin.y;
    }
    return out;
  }
}

/// Union of the selected entities, in drawing units. Empty when none have a box.
Bounds2? selectionPlotWindow(CadDocument document, Iterable<int> ids) {
  var box = const Bounds2.empty();
  for (final id in ids) {
    final entity = document.entity(id);
    if (entity == null || !entity.props.visible) continue;
    final bounds = document.boundsOfEntity(entity);
    if (!bounds.isFinite || bounds.isEmpty) continue;
    box = box.union(bounds);
  }
  if (box.isEmpty || !box.isFinite) return null;
  return box;
}

abstract class _PlotSink implements GeometrySink {
  abstract int plotRotation;
  abstract double plotScale;
  abstract double plotOffsetX;
  abstract double plotOffsetY;
  abstract double? sheetWidth;
  abstract double? sheetHeight;
  void frame(Bounds2 box);

  /// Starts a clip group for the next primitives.
  void beginClip(Bounds2 box);

  /// Ends the current clip group.
  void endClip();

  /// One path containing every segment in [xy], interleaved as x0 y0 x1 y1.
  void lineSegments(Float64List xy, ResolvedStyle style);
}

class _SvgSink implements _PlotSink {
  final _textPainter = TextRunPainter(paragraphs: ParagraphCache());
  _SvgSink({required this.strokeWidth});

  @override
  var plotRotation = 0;
  @override
  var plotScale = 1.0;
  @override
  var plotOffsetX = 0.0;
  @override
  var plotOffsetY = 0.0;
  @override
  double? sheetWidth;
  @override
  double? sheetHeight;
  final double strokeWidth;
  final StringBuffer _defs = StringBuffer();
  final StringBuffer _body = StringBuffer();

  /// Clip rectangles, reused so a sheet full of labels does not repeat the
  /// same `clipPath` for every run.
  final Map<Bounds2, String> _clipIds = {};
  int _clipDepth = 0;

  @override
  void beginClip(Bounds2 box) {
    final id = _clipIds.putIfAbsent(box, () {
      final next = 'vp${_clipIds.length + 1}';
      _defs.writeln(
        '<clipPath id="$next">'
        '<rect x="${box.minX}" y="${-box.maxY}" width="${box.width}" '
        'height="${box.height}"/>'
        '</clipPath>',
      );
      return next;
    });
    _body.writeln('<g clip-path="url(#$id)">');
    _clipDepth++;
  }

  @override
  void endClip() {
    if (_clipDepth == 0) return;
    _body.writeln('</g>');
    _clipDepth--;
  }

  @override
  void frame(Bounds2 box) => rect(box);

  @override
  void polyline(Float64List xy, ResolvedStyle style, {bool closed = false}) {
    if (xy.length < 4) return;
    final color = _css(style);
    final buffer = StringBuffer('M ${xy[0]} ${-xy[1]}');
    for (var i = 2; i < xy.length; i += 2) {
      buffer.write(' L ${xy[i]} ${-xy[i + 1]}');
    }
    if (closed) buffer.write(' Z');
    _body.writeln(
      '<path d="$buffer" fill="none" stroke="$color" '
      'stroke-width="$strokeWidth"/>',
    );
  }

  @override
  void point(double x, double y, ResolvedStyle style) {
    _body.writeln(
      '<circle cx="$x" cy="${-y}" r="${strokeWidth * 2}" fill="${_css(style)}"/>',
    );
  }

  @override
  void lineSegments(Float64List xy, ResolvedStyle style) {
    if (xy.length < 4) return;
    final color = _css(style);
    final buffer = StringBuffer();
    for (var i = 0; i + 3 < xy.length; i += 4) {
      if (i > 0) buffer.write(' ');
      buffer.write('M ${xy[i]} ${-xy[i + 1]} L ${xy[i + 2]} ${-xy[i + 3]}');
    }
    _body.writeln(
      '<path d="$buffer" fill="none" stroke="$color" '
      'stroke-width="$strokeWidth"/>',
    );
  }

  @override
  void fill(
    Float64List xy,
    ResolvedStyle style, {
    List<Float64List> holes = const [],
  }) {
    if (xy.length < 6) return;
    final buffer = StringBuffer('M ${xy[0]} ${-xy[1]}');
    for (var i = 2; i < xy.length; i += 2) {
      buffer.write(' L ${xy[i]} ${-xy[i + 1]}');
    }
    buffer.write(' Z');
    for (final hole in holes) {
      if (hole.length < 6) continue;
      buffer.write(' M ${hole[0]} ${-hole[1]}');
      for (var i = 2; i < hole.length; i += 2) {
        buffer.write(' L ${hole[i]} ${-hole[i + 1]}');
      }
      buffer.write(' Z');
    }
    _body.writeln(
      '<path d="$buffer" fill="${_css(style)}" fill-rule="evenodd"/>',
    );
  }

  @override
  void text(TextGeometry geometry, ResolvedStyle style) {
    final origin = geometry.origin;
    final family = _vectorFamily(geometry);
    if (geometry.height <= 0 ||
        !geometry.height.isFinite ||
        geometry.widthFactor <= 0) {
      return;
    }
    final baseline = _textPainter.modelBaseline(geometry);
    final shear = geometry.obliqueAngle * 180 / math.pi;
    final rotation = -geometry.rotation * 180 / math.pi;
    final width = geometry.widthFactor;
    final fontSize = _vectorFontSize(geometry);
    final spacing = (geometry.tracking - 1) * fontSize;
    final decoration = [
      if (geometry.underline) 'underline',
      if (geometry.overline) 'overline',
      if (geometry.strike) 'line-through',
    ].join(' ');
    _body.writeln(
      '<text fill="${_css(style)}" xml:space="preserve" '
      'font-size="$fontSize" '
      'font-family="${_escape(family)}, ${_escape(_vectorFonts.cjkFamily)}" '
      'letter-spacing="$spacing" '
      '${decoration.isEmpty ? '' : 'text-decoration="$decoration" '}'
      'transform="translate(${origin.x} ${-origin.y}) rotate($rotation) '
      'scale(${geometry.backwards ? -1 : 1} ${geometry.upsideDown ? -1 : 1}) '
      'translate(${baseline.x} ${baseline.y}) skewX($shear) scale($width 1)">'
      '${_escape(geometry.text)}</text>',
    );
  }

  @override
  void image(ImageGeometry geometry, ResolvedStyle style) {
    // Raster images are omitted from the SVG plot; the frame is kept so the
    // sheet still shows that something was there.
    final o = geometry.origin;
    final u = geometry.uVector;
    final v = geometry.vVector;
    polyline(
      Float64List.fromList([
        o.x,
        o.y,
        o.x + u.x,
        o.y + u.y,
        o.x + u.x + v.x,
        o.y + u.y + v.y,
        o.x + v.x,
        o.y + v.y,
      ]),
      style,
      closed: true,
    );
  }

  void rect(Bounds2 box) {
    _body.writeln(
      '<rect x="${box.minX}" y="${-box.maxY}" width="${box.width}" '
      'height="${box.height}" fill="none" stroke="#888" '
      'stroke-width="$strokeWidth"/>',
    );
  }

  String finish(Bounds2 box) {
    while (_clipDepth > 0) {
      endClip();
    }
    final useSheet = sheetWidth != null && sheetHeight != null;
    final width = useSheet ? sheetWidth! : (box.width == 0 ? 297.0 : box.width);
    final height = useSheet
        ? sheetHeight!
        : (box.height == 0 ? 210.0 : box.height);
    final rot = Layout.normalizePlotRotation(plotRotation);
    final swap = rot == 90 || rot == 270;
    final pageW = swap ? height : width;
    final pageH = swap ? width : height;
    final originX = useSheet ? 0.0 : box.minX;
    final originY = useSheet ? 0.0 : box.minY;
    final cx = originX + width / 2;
    final cy = -(originY + height) + height / 2;
    final viewX = swap ? cx - pageW / 2 : originX;
    final viewY = swap ? cy - pageH / 2 : -(originY + height);
    var inner = '$_body';
    if (useSheet) {
      inner =
          '<g transform="translate($plotOffsetX ${-plotOffsetY}) '
          'scale($plotScale) translate(${-box.minX} ${box.minY})">\n'
          '$inner</g>\n';
    }
    final wrapped = rot == 0
        ? inner
        : '<g transform="rotate(${-rot} $cx $cy)">\n$inner</g>\n';
    final defs = _defs.isEmpty ? '' : '  <defs>\n$_defs  </defs>\n';
    return '<?xml version="1.0" encoding="UTF-8"?>\n'
        '<svg xmlns="http://www.w3.org/2000/svg" '
        'viewBox="$viewX $viewY $pageW $pageH" '
        'width="${pageW}mm" height="${pageH}mm">\n'
        '$defs'
        '$wrapped'
        '</svg>\n';
  }

  static const _aci = [
    0x000000,
    0xFF0000,
    0xFFFF00,
    0x00FF00,
    0x00FFFF,
    0x0000FF,
    0xFF00FF,
    0x000000,
    0x808080,
    0xC0C0C0,
  ];

  static String _css(ResolvedStyle style) {
    final color = style.color;
    final rgb = color.kind == ColorKind.trueColor
        ? color.value
        : _aci[color.value.clamp(0, _aci.length - 1)];
    final r = (rgb >> 16) & 0xFF;
    final g = (rgb >> 8) & 0xFF;
    final b = rgb & 0xFF;
    return '#${r.toRadixString(16).padLeft(2, '0')}'
        '${g.toRadixString(16).padLeft(2, '0')}'
        '${b.toRadixString(16).padLeft(2, '0')}';
  }

  static String _escape(String text) => text
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');
}

/// Minimal PDF 1.4: one page, stroked and filled paths, and shaped text masks.
class _PdfSink implements _PlotSink {
  _PdfSink({required this.strokeWidth});

  @override
  var plotRotation = 0;
  @override
  var plotScale = 1.0;
  @override
  var plotOffsetX = 0.0;
  @override
  var plotOffsetY = 0.0;
  @override
  double? sheetWidth;
  @override
  double? sheetHeight;
  final double strokeWidth;
  final StringBuffer _ops = StringBuffer();
  final _textPainter = TextRunPainter(paragraphs: ParagraphCache());
  final _textRuns = <({Bounds2 bounds, TextGeometry geometry, int rgb})>[];
  int _clipDepth = 0;

  @override
  void beginClip(Bounds2 box) {
    _ops.writeln('q');
    _path(
      Float64List.fromList([
        box.minX,
        box.minY,
        box.maxX,
        box.minY,
        box.maxX,
        box.maxY,
        box.minX,
        box.maxY,
      ]),
      closed: true,
    );
    _ops.writeln('W n');
    _clipDepth++;
  }

  @override
  void endClip() {
    if (_clipDepth == 0) return;
    _ops.writeln('Q');
    _clipDepth--;
  }

  @override
  void frame(Bounds2 box) {
    _ops.writeln('0.53 0.53 0.53 RG');
    _ops.writeln('${_pdfNum(strokeWidth)} w');
    _path(
      Float64List.fromList([
        box.minX,
        box.minY,
        box.maxX,
        box.minY,
        box.maxX,
        box.maxY,
        box.minX,
        box.maxY,
      ]),
      closed: true,
    );
    _ops.writeln('S');
  }

  @override
  void polyline(Float64List xy, ResolvedStyle style, {bool closed = false}) {
    if (xy.length < 4) return;
    _stroke(style);
    _path(xy, closed: closed);
    _ops.writeln('S');
  }

  @override
  void point(double x, double y, ResolvedStyle style) {
    final r = strokeWidth * 2;
    _fill(style);
    _ops.writeln(
      '${_pdfNum(x - r)} ${_pdfNum(y - r)} ${_pdfNum(r * 2)} ${_pdfNum(r * 2)} re',
    );
    _ops.writeln('f');
  }

  @override
  void lineSegments(Float64List xy, ResolvedStyle style) {
    if (xy.length < 4) return;
    _stroke(style);
    for (var i = 0; i + 3 < xy.length; i += 4) {
      _ops.writeln('${_pdfNum(xy[i])} ${_pdfNum(xy[i + 1])} m');
      _ops.writeln('${_pdfNum(xy[i + 2])} ${_pdfNum(xy[i + 3])} l');
    }
    _ops.writeln('S');
  }

  @override
  void fill(
    Float64List xy,
    ResolvedStyle style, {
    List<Float64List> holes = const [],
  }) {
    if (xy.length < 6) return;
    _fill(style);
    _path(xy, closed: true);
    for (final hole in holes) {
      if (hole.length < 6) continue;
      _path(hole, closed: true);
    }
    _ops.writeln('f*');
  }

  @override
  void text(TextGeometry geometry, ResolvedStyle style) {
    final measured = _textPainter.modelBounds(geometry);
    if (measured.isEmpty || !measured.diagonal.isFinite) return;
    final bounds = measured.inflated(geometry.height * 0.25);
    _textRuns.add((bounds: bounds, geometry: geometry, rgb: _plotColor(style)));
    final unicode = geometry.text.codeUnits
        .map((unit) => unit.toRadixString(16).padLeft(4, '0'))
        .join();
    _ops.writeln('/Span << /ActualText <FEFF$unicode> >> BDC');
    _ops.writeln('q');
    _ops.writeln(
      '${_pdfNum(bounds.width)} 0 0 ${_pdfNum(bounds.height)} '
      '${_pdfNum(bounds.minX)} ${_pdfNum(bounds.minY)} cm',
    );
    _ops.writeln('/Text${_textRuns.length} Do');
    _ops.writeln('Q');
    _ops.writeln('EMC');
  }

  @override
  void image(ImageGeometry geometry, ResolvedStyle style) {
    final o = geometry.origin;
    final u = geometry.uVector;
    final v = geometry.vVector;
    polyline(
      Float64List.fromList([
        o.x,
        o.y,
        o.x + u.x,
        o.y + u.y,
        o.x + u.x + v.x,
        o.y + u.y + v.y,
        o.x + v.x,
        o.y + v.y,
      ]),
      style,
      closed: true,
    );
  }

  void _path(Float64List xy, {required bool closed}) {
    _ops.writeln('${_pdfNum(xy[0])} ${_pdfNum(xy[1])} m');
    for (var i = 2; i < xy.length; i += 2) {
      _ops.writeln('${_pdfNum(xy[i])} ${_pdfNum(xy[i + 1])} l');
    }
    if (closed) _ops.writeln('h');
  }

  void _stroke(ResolvedStyle style) {
    final rgb = _plotRgb(style);
    _ops.writeln('${rgb[0]} ${rgb[1]} ${rgb[2]} RG');
    _ops.writeln('${_pdfNum(strokeWidth)} w');
  }

  void _fill(ResolvedStyle style) {
    final rgb = _plotRgb(style);
    _ops.writeln('${rgb[0]} ${rgb[1]} ${rgb[2]} rg');
  }

  Future<Uint8List> finish(Bounds2 box) async {
    while (_clipDepth > 0) {
      endClip();
    }
    const mmToPt = 72.0 / 25.4;
    final useSheet = sheetWidth != null && sheetHeight != null;
    final width = useSheet ? sheetWidth! : (box.width == 0 ? 297.0 : box.width);
    final height = useSheet
        ? sheetHeight!
        : (box.height == 0 ? 210.0 : box.height);
    final rot = Layout.normalizePlotRotation(plotRotation);
    final swap = rot == 90 || rot == 270;
    final pageW = swap ? height : width;
    final pageH = swap ? width : height;
    final twist = _plotRotationCm(rot, width, height);
    final content = StringBuffer()
      ..writeln('q')
      ..writeln('${_pdfNum(mmToPt)} 0 0 ${_pdfNum(mmToPt)} 0 0 cm');
    if (rot != 0) {
      content.writeln(
        '${_pdfNum(twist.a)} ${_pdfNum(twist.b)} ${_pdfNum(twist.c)} '
        '${_pdfNum(twist.d)} ${_pdfNum(twist.e)} ${_pdfNum(twist.f)} cm',
      );
    }
    if (useSheet) {
      content.writeln(
        '1 0 0 1 ${_pdfNum(plotOffsetX)} ${_pdfNum(plotOffsetY)} cm',
      );
      if ((plotScale - 1).abs() > 1e-12) {
        content.writeln(
          '${_pdfNum(plotScale)} 0 0 ${_pdfNum(plotScale)} 0 0 cm',
        );
      }
    }
    content
      ..writeln('1 0 0 1 ${_pdfNum(-box.minX)} ${_pdfNum(-box.minY)} cm')
      ..write(_ops)
      ..writeln('Q');
    final images = <_PdfTextImage>[];
    for (final (:bounds, :geometry, :rgb) in _textRuns) {
      final outputScale = useSheet ? plotScale : 1.0;
      final resolution = math.min(
        4096 / math.max(bounds.width, bounds.height),
        math.max(64 / geometry.height, 300 / 25.4 * outputScale),
      );
      final imageWidth = math.max(1, (bounds.width * resolution).ceil());
      final imageHeight = math.max(1, (bounds.height * resolution).ceil());
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      final horizontalScale = imageWidth / bounds.width;
      final verticalScale = imageHeight / bounds.height;
      canvas.scale(1, verticalScale / horizontalScale);
      final item = TextItem.project(
        geometry,
        PixelSpace(
          scale: horizontalScale,
          originX: -bounds.minX * horizontalScale,
          originY: bounds.maxY * horizontalScale,
          dpr: 1,
        ),
        color: const ui.Color(0xFFFFFFFF),
        fontFamily: _vectorFamily(geometry),
      );
      _textPainter.paint(canvas, item, 1, exactText: true);
      final picture = recorder.endRecording();
      try {
        final image = await picture.toImage(imageWidth, imageHeight);
        try {
          final pixels = await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          );
          if (pixels == null) throw StateError('Could not encode PDF text.');
          final mask = Uint8List(imageWidth * imageHeight);
          for (var index = 0; index < mask.length; index++) {
            mask[index] = pixels.getUint8(index * 4 + 3);
          }
          images.add(
            _PdfTextImage(imageWidth, imageHeight, rgb, zlib.encode(mask)),
          );
        } finally {
          image.dispose();
        }
      } finally {
        picture.dispose();
      }
    }
    return _pdfBytes(
      pageWidth: pageW * mmToPt,
      pageHeight: pageH * mmToPt,
      content: content.toString(),
      images: images,
    );
  }
}

({double a, double b, double c, double d, double e, double f}) _plotRotationCm(
  int rotation,
  double width,
  double height,
) {
  return switch (rotation) {
    90 => (a: 0, b: 1, c: -1, d: 0, e: height, f: 0),
    180 => (a: -1, b: 0, c: 0, d: -1, e: width, f: height),
    270 => (a: 0, b: -1, c: 1, d: 0, e: 0, f: width),
    _ => (a: 1, b: 0, c: 0, d: 1, e: 0, f: 0),
  };
}

int _plotColor(ResolvedStyle style) {
  const aci = [
    0x000000,
    0xFF0000,
    0xFFFF00,
    0x00FF00,
    0x00FFFF,
    0x0000FF,
    0xFF00FF,
    0x000000,
    0x808080,
    0xC0C0C0,
  ];
  final color = style.color;
  return color.kind == ColorKind.trueColor
      ? color.value
      : aci[color.value.clamp(0, aci.length - 1)];
}

List<String> _plotRgb(ResolvedStyle style) {
  final rgb = _plotColor(style);
  return [
    _pdfNum(((rgb >> 16) & 0xFF) / 255),
    _pdfNum(((rgb >> 8) & 0xFF) / 255),
    _pdfNum((rgb & 0xFF) / 255),
  ];
}

String _pdfNum(double value) {
  if (value == 0) return '0';
  if (value == value.roundToDouble()) return value.round().toString();
  var text = value.toStringAsFixed(5);
  while (text.endsWith('0')) {
    text = text.substring(0, text.length - 1);
  }
  if (text.endsWith('.')) text = text.substring(0, text.length - 1);
  return text;
}

class _PdfTextImage {
  const _PdfTextImage(this.width, this.height, this.rgb, this.mask);

  final int width;
  final int height;
  final int rgb;
  final List<int> mask;
}

/// Face the live canvas would use for [geometry].
///
/// The vector writers only reach a TTF run when the SHX font is not loaded,
/// so they resolve the same fallback the painter does.
const _vectorFonts = DrawingFontMap();

String _vectorFamily(TextGeometry geometry) =>
    _vectorFonts.resolve(styleFont: geometry.fontFamily, text: geometry.text);

/// Em size that draws [geometry] at its CAD cap height.
///
/// `TextGeometry.height` is a cap height, while the layout spaced the runs
/// with [ParagraphCache], which sizes a paragraph by the same cap ratio.
/// Writing the cap height as the font size (the old behaviour) drew the text
/// smaller than the advance between runs, so text and its next run drifted
/// apart once the cap ratio was corrected.
double _vectorFontSize(TextGeometry geometry) =>
    geometry.height / _vectorFonts.capRatioOf(_vectorFamily(geometry));

Uint8List _pdfBytes({
  required double pageWidth,
  required double pageHeight,
  required String content,
  required List<_PdfTextImage> images,
}) {
  final chunks = <List<int>>[];
  var cursor = 0;
  final offsets = <int>[0];

  void write(String text) {
    final bytes = utf8.encode(text);
    chunks.add(bytes);
    cursor += bytes.length;
  }

  void obj(int id, String body) {
    offsets.add(cursor);
    write('$id 0 obj\n$body\nendobj\n');
  }

  void stream(int id, String attributes, List<int> bytes) {
    offsets.add(cursor);
    write('$id 0 obj\n<< $attributes /Length ${bytes.length} >>\nstream\n');
    chunks.add(bytes);
    cursor += bytes.length;
    write('\nendstream\nendobj\n');
  }

  write('%PDF-1.4\n');
  obj(1, '<< /Type /Catalog /Pages 2 0 R >>');
  obj(2, '<< /Type /Pages /Kids [3 0 R] /Count 1 >>');
  obj(
    3,
    '<< /Type /Page /Parent 2 0 R '
    '/MediaBox [0 0 ${_pdfNum(pageWidth)} ${_pdfNum(pageHeight)}] '
    '/Contents 4 0 R '
    '/Resources << /XObject << ${[for (var index = 0; index < images.length; index++) '/Text${index + 1} ${5 + index * 2} 0 R'].join(' ')} >> >> >>',
  );

  stream(4, '', utf8.encode(content));
  for (final (index, image) in images.indexed) {
    final id = 5 + index * 2;
    final info =
        '/Type /XObject /Subtype /Image /Width ${image.width} '
        '/Height ${image.height} /Filter /FlateDecode';
    final color = zlib.encode(Uint8List(image.width * image.height));
    final rgb = [image.rgb >> 16, image.rgb >> 8, image.rgb]
        .map(
          (component) => (component & 0xFF).toRadixString(16).padLeft(2, '0'),
        )
        .join();
    stream(
      id,
      '$info /ColorSpace [/Indexed /DeviceRGB 0 <$rgb>] '
      '/BitsPerComponent 8 /SMask ${id + 1} 0 R',
      color,
    );
    stream(
      id + 1,
      '$info /ColorSpace /DeviceGray /BitsPerComponent 8',
      image.mask,
    );
  }

  final xrefAt = cursor;
  write('xref\n0 ${offsets.length}\n');
  write('0000000000 65535 f \n');
  for (var i = 1; i < offsets.length; i++) {
    write('${offsets[i].toString().padLeft(10, '0')} 00000 n \n');
  }
  write(
    'trailer\n<< /Size ${offsets.length} /Root 1 0 R >>\nstartxref\n$xrefAt\n%%EOF\n',
  );

  final out = BytesBuilder(copy: false);
  for (final chunk in chunks) {
    out.add(chunk);
  }
  return out.toBytes();
}
