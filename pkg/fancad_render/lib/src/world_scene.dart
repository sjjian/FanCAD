import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fancad_core/fancad_core.dart';
import 'package:meta/meta.dart';

import 'batch.dart';
import 'block_cache.dart';
import 'device_space.dart';
import 'drawing_font.dart';
import 'line_aligner.dart';
import 'palette.dart';
import 'picking.dart';
import 'polyline_simplify.dart';
import 'tessellation_cache.dart';
import 'text_atlas.dart';
import 'text_cache.dart';
import 'text_painter.dart';
import 'viewport.dart';

/// A retained display list in drawing coordinates.
///
/// Nothing here is projected to the screen. The camera is applied once per
/// frame by [WorldScenePainter], so a pan or a zoom never has to rebuild the
/// geometry and never reveals a border the list does not hold.
///
/// Each [WorldPass] is a drawing-order bucket; inside one, primitives follow
/// the order their first entity was emitted, so a later solid can cover an
/// earlier line without giving up the batch merge.
class WorldScene {
  WorldScene({
    required this.viewport,
    required this.origin,
    required this.passes,
    required this.entityCount,
    required this.segmentCount,
    required this.buildTime,
    required this.bounds,
    required this.spaceName,
    this.previewDetail = WorldSceneBuilder.previewDetail,
  });

  /// Camera the scene was flattened for. Curves and collapse decisions follow
  /// its tolerance; position does not.
  final CadViewport viewport;

  /// Block whose entities this list holds: the layout's block, or the one being
  /// edited. A list for another space must not be painted, even while its
  /// replacement is still being flattened.
  final String spaceName;

  /// Local origin subtracted from every vertex, so Float32 buffers keep their
  /// precision on drawings whose coordinates are in the hundred-thousands.
  final Vec2 origin;

  final List<WorldPass> passes;
  final int entityCount;
  final int segmentCount;
  final Duration buildTime;
  final Bounds2 bounds;

  /// The [WorldSceneBuilder.previewDetail] the scene was flattened with.
  /// Comparing it keeps a scene retained across a hot reload from masking a
  /// change to the level-of-detail policy.
  final double previewDetail;

  /// Flattened batches and items across every draw-order pass, for tests and
  /// callers that do not care which pass they came from.
  List<WorldLineBatch> get lineBatches => _ofType<WorldLineBatch>();
  List<WorldPointBatch> get pointBatches => _ofType<WorldPointBatch>();
  List<WorldFillBatch> get fillBatches => _ofType<WorldFillBatch>();
  List<WorldImageItem> get images => _ofType<WorldImageItem>();
  List<WorldTextItem> get texts => [for (final pass in passes) ...pass.texts];

  List<T> _ofType<T extends WorldPrimitive>() => [
    for (final pass in passes)
      for (final item in pass.items)
        if (item is T) item,
  ];
}

/// One drawable in a [WorldPass], in the order it first appeared.
///
/// Batches stay merged by colour and line weight, so a pass is a compromise:
/// each batch is drawn where its first entity was, not where every one of its
/// entities was. That keeps one draw call per style while still letting a
/// later solid cover an earlier line.
sealed class WorldPrimitive {
  /// Drawing-order bucket this primitive belongs to. Zero unless a caller
  /// supplied an explicit order for the entity that produced it.
  int get order;
}

/// One drawing-order bucket of a [WorldScene].
class WorldPass {
  const WorldPass({
    required this.order,
    this.items = const [],
    this.texts = const [],
  });

  final int order;

  /// Images, fills, lines and points, in document order.
  final List<WorldPrimitive> items;

  /// Text runs. Kept apart because the painter batches them through the atlas
  /// and draws them after the geometry.
  final List<WorldTextItem> texts;
}

@immutable
class WorldLineKey {
  const WorldLineKey({
    required this.color,
    required this.lineWeight,
    required this.lineType,
    required this.lineTypeScale,
    required this.order,
    required this.dashed,
  });

  final ui.Color color;
  final int lineWeight;
  final String lineType;
  final double lineTypeScale;
  final int order;
  final bool dashed;

  @override
  bool operator ==(Object other) =>
      other is WorldLineKey &&
      other.color == color &&
      other.lineWeight == lineWeight &&
      other.lineType == lineType &&
      other.lineTypeScale == lineTypeScale &&
      other.order == order &&
      other.dashed == dashed;

  @override
  int get hashCode =>
      Object.hash(color, lineWeight, lineType, lineTypeScale, order, dashed);
}

/// Line segments in local drawing coordinates, sharing one style.
class WorldLineBatch implements WorldPrimitive {
  WorldLineBatch(this.key, this.pattern);

  final WorldLineKey key;

  @override
  int get order => key.order;

  /// Dash lengths in drawing units, already multiplied by the line-type
  /// scales. Null for a solid stroke.
  final List<double>? pattern;

  final Float32Buffer solid = Float32Buffer();
  final Float32Buffer dashed = Float32Buffer();
  Bounds2 bounds = const Bounds2.empty();
  WorldCells? solidCells;
  WorldCells? dashedCells;

  int get segmentCount => solid.length ~/ 4;

  /// Sorts both variants into a world-space grid before the scene is frozen.
  void indexCells() {
    solidCells = _WorldCellBuilder.build(solid, bounds);
    if (dashed.isNotEmpty) {
      dashedCells = _WorldCellBuilder.build(dashed, bounds);
    }
  }

  /// Adds one polyline of local coordinates.
  void add(Float64List local, {required bool closed}) {
    final count = local.length ~/ 2;
    if (count < 2) return;
    bounds = bounds.union(Bounds2.fromXY(local));
    for (var i = 0; i + 1 < count; i++) {
      final o = i * 2;
      solid.add4(local[o], local[o + 1], local[o + 2], local[o + 3]);
    }
    if (closed && count > 2) {
      solid.add4(
        local[count * 2 - 2],
        local[count * 2 - 1],
        local[0],
        local[1],
      );
    }
    final dash = pattern;
    if (dash != null && dash.isNotEmpty) {
      _addDashed(local, count, dash, closed: closed);
    }
  }

  void _addDashed(
    Float64List local,
    int count,
    List<double> dashes, {
    required bool closed,
  }) {
    var dashIndex = 0;
    var remaining = dashes[0];
    var drawing = true;
    var budget = 100000;

    void walk(double x0, double y0, double x1, double y1) {
      var length = math.sqrt((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0));
      if (length <= 0) return;
      final dirX = (x1 - x0) / length;
      final dirY = (y1 - y0) / length;
      var startX = x0;
      var startY = y0;
      while (length > 1e-9 && budget-- > 0) {
        final step = math.min(remaining, length);
        final endX = startX + dirX * step;
        final endY = startY + dirY * step;
        if (drawing) dashed.add4(startX, startY, endX, endY);
        startX = endX;
        startY = endY;
        length -= step;
        remaining -= step;
        if (remaining <= 1e-9) {
          dashIndex = (dashIndex + 1) % dashes.length;
          remaining = dashes[dashIndex];
          drawing = !drawing;
        }
      }
    }

    for (var i = 0; i + 1 < count && budget > 0; i++) {
      final o = i * 2;
      walk(local[o], local[o + 1], local[o + 2], local[o + 3]);
    }
    if (closed && count > 2 && budget > 0) {
      walk(local[count * 2 - 2], local[count * 2 - 1], local[0], local[1]);
    }
    // A pathological pattern on a long line must not turn one segment into
    // millions. The solid buffer is already there as the fallback.
    if (budget < 0) dashed.clear();
  }
}

/// Spatial grid over one retained line batch.
class WorldCells {
  const WorldCells({
    required this.starts,
    required this.bounds,
    required this.wideBounds,
  });

  /// Entry c through c + 1 is cell c; the last entry starts the wide tail.
  final Int32List starts;
  final List<Bounds2> bounds;
  final Bounds2? wideBounds;

  int get cellCount => bounds.length;
}

/// Cuts one vertex buffer into a world-space grid, in place.
class _WorldCellBuilder {
  static const int side = 16;
  static const int cellCount = side * side;
  static const int minimumSegments = 256;

  static WorldCells? build(Float32Buffer buffer, Bounds2 box) {
    final count = buffer.length ~/ 4;
    if (count < minimumSegments) return null;
    if (!(box.width > 0) || !(box.height > 0)) return null;
    final cellWidth = box.width / side;
    final cellHeight = box.height / side;
    final xy = buffer.writable;
    final bucketOf = Int32List(count);
    final counts = Int32List(cellCount + 1);
    int column(double x) =>
        ((x - box.minX) / cellWidth).floor().clamp(0, side - 1);
    int row(double y) =>
        ((y - box.minY) / cellHeight).floor().clamp(0, side - 1);
    for (var s = 0; s < count; s++) {
      final o = s * 4;
      final x0 = xy[o], y0 = xy[o + 1], x1 = xy[o + 2], y1 = xy[o + 3];
      final cx0 = column(math.min(x0, x1));
      final cx1 = column(math.max(x0, x1));
      final cy0 = row(math.min(y0, y1));
      final cy1 = row(math.max(y0, y1));
      final bucket = cx0 == cx1 && cy0 == cy1 ? cy0 * side + cx0 : cellCount;
      bucketOf[s] = bucket;
      counts[bucket]++;
    }

    final starts = Int32List(cellCount + 1);
    var at = 0;
    for (var c = 0; c <= cellCount; c++) {
      starts[c] = at;
      at += counts[c];
    }

    final sorted = Float32List(count * 4);
    final cursor = Int32List.fromList(starts);
    for (var s = 0; s < count; s++) {
      final to = cursor[bucketOf[s]] * 4;
      final from = s * 4;
      sorted[to] = xy[from];
      sorted[to + 1] = xy[from + 1];
      sorted[to + 2] = xy[from + 2];
      sorted[to + 3] = xy[from + 3];
      cursor[bucketOf[s]]++;
    }
    xy.setRange(0, count * 4, sorted);

    final slack = math.max(cellWidth, cellHeight) * 0.05 + 1e-9;
    final bounds = List<Bounds2>.generate(cellCount, (c) {
      final left = box.minX + (c % side) * cellWidth;
      final bottom = box.minY + (c ~/ side) * cellHeight;
      return Bounds2(
        left - slack,
        bottom - slack,
        left + cellWidth + slack,
        bottom + cellHeight + slack,
      );
    });

    final wideStart = starts[cellCount];
    Bounds2? wide;
    if (wideStart < count) {
      var minX = double.infinity;
      var minY = double.infinity;
      var maxX = double.negativeInfinity;
      var maxY = double.negativeInfinity;
      for (var o = wideStart * 4; o + 3 < count * 4; o += 4) {
        for (var k = 0; k < 4; k += 2) {
          final x = xy[o + k], y = xy[o + k + 1];
          if (x < minX) minX = x;
          if (x > maxX) maxX = x;
          if (y < minY) minY = y;
          if (y > maxY) maxY = y;
        }
      }
      wide = Bounds2(minX, minY, maxX, maxY);
    }
    return WorldCells(starts: starts, bounds: bounds, wideBounds: wide);
  }
}

@immutable
class WorldPointKey {
  const WorldPointKey({
    required this.color,
    required this.lineWeight,
    required this.order,
  });

  final ui.Color color;
  final int lineWeight;
  final int order;

  @override
  bool operator ==(Object other) =>
      other is WorldPointKey &&
      other.color == color &&
      other.lineWeight == lineWeight &&
      other.order == order;

  @override
  int get hashCode => Object.hash(color, lineWeight, order);
}

class WorldPointBatch implements WorldPrimitive {
  WorldPointBatch(this.key);

  final WorldPointKey key;

  @override
  int get order => key.order;

  final Float32Buffer points = Float32Buffer();
  Bounds2 bounds = const Bounds2.empty();

  void add(double x, double y) {
    points.add2(x, y);
    bounds = bounds.expandToInclude(x, y);
  }
}

@immutable
class WorldFillKey {
  const WorldFillKey({required this.color, required this.order, this.clip});

  final ui.Color color;
  final int order;

  /// Clip rectangle this fill was emitted under, in drawing coordinates.
  ///
  /// Batches with different clips stay separate so the vector writer can wrap
  /// each group in its own `clipPath`.
  final Bounds2? clip;

  @override
  bool operator ==(Object other) =>
      other is WorldFillKey &&
      other.color == color &&
      other.order == order &&
      other.clip == clip;

  @override
  int get hashCode => Object.hash(color, order, clip);
}

class WorldFillBatch implements WorldPrimitive {
  WorldFillBatch(this.key);

  final WorldFillKey key;

  @override
  int get order => key.order;

  final ui.Path path = ui.Path()..fillType = ui.PathFillType.evenOdd;
  final List<Float64List> rings = [];
  Bounds2 bounds = const Bounds2.empty();
  int ringCount = 0;

  bool get isEmpty => ringCount == 0;

  void addRing(Float64List local, {required bool keepRings}) {
    final count = local.length ~/ 2;
    if (count < 3) return;
    bounds = bounds.union(Bounds2.fromXY(local));
    path.moveTo(local[0], local[1]);
    for (var i = 1; i < count; i++) {
      path.lineTo(local[i * 2], local[i * 2 + 1]);
    }
    path.close();
    if (keepRings) rings.add(Float64List.fromList(local));
    ringCount++;
  }
}

@immutable
class WorldTextItem {
  const WorldTextItem({
    required this.geometry,
    required this.color,
    required this.fontFamily,
    required this.order,
    required this.bounds,
    this.clip,
  });

  final TextGeometry geometry;
  final ui.Color color;
  final String fontFamily;
  final int order;
  final Bounds2 bounds;

  /// Clip rectangle for output, in drawing coordinates. A model-space label
  /// seen through a paper viewport is cut at the viewport edge on screen, in a
  /// PNG and in a vector plot alike.
  final Bounds2? clip;
}

@immutable
class WorldImageItem implements WorldPrimitive {
  const WorldImageItem({
    required this.geometry,
    required this.order,
    this.clip,
  });

  final ImageGeometry geometry;

  @override
  final int order;

  /// Clip rectangle for output, in drawing coordinates.
  final Bounds2? clip;
}

/// Collects world-space primitives and merges them by render state.
class WorldSink implements GeometrySink {
  WorldSink({
    required this.origin,
    required this.reference,
    required this.palette,
    required this.fonts,
    this.lineTypes = const {},
    this.globalLineTypeScale = 1,
    this.simplifyPixels = 0.15,
    this.keepFillRings = false,
  }) : pixels = reference.pixels;

  final Vec2 origin;
  final CadViewport reference;
  final double simplifyPixels;
  late final double _simplifyWorld = reference.pixelsToWorld(simplifyPixels);
  final AciPalette palette;
  final DrawingFontMap fonts;
  final Map<String, List<double>> lineTypes;
  final double globalLineTypeScale;
  final PixelSpace pixels;

  /// Retains fill rings for a vector writer; the live canvas only needs the
  /// [ui.Path] it draws every frame.
  final bool keepFillRings;

  /// Clip applied to the primitives that follow, in drawing coordinates.
  ///
  /// A paper viewport clips its model window; an export clips its build
  /// window. Lines are cut exactly here; fills, images and text carry it to
  /// the painter and to the vector writer.
  Bounds2? worldClip;

  /// Drawing-order bucket every following primitive belongs to.
  ///
  /// Stays zero unless a caller supplied an explicit order for the entity. A
  /// per-entity order would break the batch merge and make one draw call per
  /// entity, which is worse than approximate ordering.
  int drawOrder = 0;

  final Map<WorldLineKey, WorldLineBatch> lineBatches = {};
  final Map<WorldPointKey, WorldPointBatch> pointBatches = {};
  final Map<WorldFillKey, WorldFillBatch> fillBatches = {};

  /// Labels in emission order. Not in [orderLog]: the painter draws every
  /// label after the geometry and buckets them through the text atlas.
  final List<WorldTextItem> texts = [];

  /// Batches and image items in the order they were first touched.
  ///
  /// A batch stays merged across the whole scene, so this is the order of its
  /// first entity. It is enough to let a solid drawn after a line cover it
  /// without giving up the merge.
  final List<WorldPrimitive> orderLog = [];

  int get segmentCount {
    var total = 0;
    for (final batch in lineBatches.values) {
      total += batch.segmentCount;
    }
    return total;
  }

  void replay(List<CachedPrimitive> primitives) =>
      replayCachedPrimitives(this, primitives);

  ui.Color _colorFor(ResolvedStyle style) {
    final color = palette.colorOf(style.color);
    if (style.transparency <= 0) return color;
    return color.withValues(alpha: 1 - style.transparency / 100);
  }

  List<double>? _patternFor(ResolvedStyle style) {
    final raw = lineTypes[style.lineType];
    if (raw == null || raw.isEmpty) return null;
    final scale = style.lineTypeScale * globalLineTypeScale;
    if (scale <= 0 || !scale.isFinite) return null;
    final pattern = [for (final segment in raw) segment * scale];
    var total = 0.0;
    for (final segment in pattern) {
      total += segment;
    }
    if (total <= 0) return null;
    // Match the interactive painter: a pattern below a few pixels reads as a
    // solid line, and a pattern longer than the screen means the viewer is
    // inside one dash. Both are stored as solid; a settled build at another
    // scale can bring the dashes back.
    final screen = total * pixels.scale;
    if (screen < pixels.fromLogical(6) ||
        screen >
            pixels.fromLogical(reference.size.width + reference.size.height)) {
      return null;
    }
    return pattern;
  }

  WorldLineKey _lineKey(ResolvedStyle style, bool dashed) => WorldLineKey(
    color: _colorFor(style),
    lineWeight: style.lineWeight,
    lineType: style.lineType,
    lineTypeScale: style.lineTypeScale,
    order: drawOrder,
    dashed: dashed,
  );

  Float64List _local(Float64List world) {
    final out = Float64List(world.length);
    final ox = origin.x;
    final oy = origin.y;
    for (var i = 0; i < world.length; i += 2) {
      out[i] = world[i] - ox;
      out[i + 1] = world[i + 1] - oy;
    }
    return out;
  }

  @override
  void polyline(Float64List xy, ResolvedStyle style, {bool closed = false}) {
    if (xy.length < 4) return;
    if (simplifyPixels > 0) {
      xy = simplifyPolyline(xy, _simplifyWorld, closed: closed);
    }
    final clip = worldClip;
    if (clip != null) {
      _polylineClipped(xy, style, closed: closed, clip: clip);
      return;
    }
    final pattern = _patternFor(style);
    final key = _lineKey(style, pattern != null);
    var batch = lineBatches[key];
    if (batch == null) {
      batch = WorldLineBatch(key, pattern);
      lineBatches[key] = batch;
      orderLog.add(batch);
    }
    batch.add(_local(xy), closed: closed);
  }

  void _polylineClipped(
    Float64List xy,
    ResolvedStyle style, {
    required bool closed,
    required Bounds2 clip,
  }) {
    final previous = worldClip;
    worldClip = null;
    void segment(double x0, double y0, double x1, double y1) {
      final cut = _clipSegment(x0, y0, x1, y1, clip);
      if (cut == null) return;
      polyline(Float64List.fromList([cut.$1, cut.$2, cut.$3, cut.$4]), style);
    }

    final count = xy.length ~/ 2;
    for (var i = 0; i + 1 < count; i++) {
      segment(xy[i * 2], xy[i * 2 + 1], xy[(i + 1) * 2], xy[(i + 1) * 2 + 1]);
    }
    if (closed && count > 2) {
      segment(xy[(count - 1) * 2], xy[(count - 1) * 2 + 1], xy[0], xy[1]);
    }
    worldClip = previous;
  }

  static (double, double, double, double)? _clipSegment(
    double x0,
    double y0,
    double x1,
    double y1,
    Bounds2 box,
  ) {
    var c0 = _outCode(x0, y0, box);
    var c1 = _outCode(x1, y1, box);
    while (true) {
      if ((c0 | c1) == 0) return (x0, y0, x1, y1);
      if ((c0 & c1) != 0) return null;
      final code = c0 != 0 ? c0 : c1;
      late final double x;
      late final double y;
      if (code & 8 != 0) {
        x = x0 + (x1 - x0) * (box.maxY - y0) / (y1 - y0);
        y = box.maxY;
      } else if (code & 4 != 0) {
        x = x0 + (x1 - x0) * (box.minY - y0) / (y1 - y0);
        y = box.minY;
      } else if (code & 2 != 0) {
        y = y0 + (y1 - y0) * (box.maxX - x0) / (x1 - x0);
        x = box.maxX;
      } else {
        y = y0 + (y1 - y0) * (box.minX - x0) / (x1 - x0);
        x = box.minX;
      }
      if (code == c0) {
        x0 = x;
        y0 = y;
        c0 = _outCode(x0, y0, box);
      } else {
        x1 = x;
        y1 = y;
        c1 = _outCode(x1, y1, box);
      }
    }
  }

  static int _outCode(double x, double y, Bounds2 box) {
    var code = 0;
    if (x < box.minX) {
      code |= 1;
    } else if (x > box.maxX) {
      code |= 2;
    }
    if (y < box.minY) {
      code |= 4;
    } else if (y > box.maxY) {
      code |= 8;
    }
    return code;
  }

  @override
  void fill(
    Float64List xy,
    ResolvedStyle style, {
    List<Float64List> holes = const [],
  }) {
    if (xy.length < 6) return;
    final clip = worldClip;
    if (clip != null) {
      final box = Bounds2.fromXY(xy);
      if (box.isNotEmpty && !box.intersects(clip)) return;
    }
    final key = WorldFillKey(
      color: _colorFor(style),
      order: drawOrder,
      clip: clip,
    );
    var batch = fillBatches[key];
    if (batch == null) {
      batch = WorldFillBatch(key);
      fillBatches[key] = batch;
      orderLog.add(batch);
    }
    batch.addRing(_local(_simplifiedRing(xy)), keepRings: keepFillRings);
    for (final hole in holes) {
      if (hole.length >= 6) {
        batch.addRing(_local(_simplifiedRing(hole)), keepRings: keepFillRings);
      }
    }
  }

  Float64List _simplifiedRing(Float64List ring) => simplifyPixels > 0
      ? simplifyPolyline(ring, _simplifyWorld, closed: true)
      : ring;

  @override
  void point(double x, double y, ResolvedStyle style) {
    final clip = worldClip;
    if (clip != null && !clip.containsPoint(x, y)) return;
    final key = WorldPointKey(
      color: _colorFor(style),
      lineWeight: style.lineWeight,
      order: drawOrder,
    );
    final local = _local(Float64List.fromList([x, y]));
    var batch = pointBatches[key];
    if (batch == null) {
      batch = WorldPointBatch(key);
      pointBatches[key] = batch;
      orderLog.add(batch);
    }
    batch.add(local[0], local[1]);
  }

  @override
  void text(TextGeometry geometry, ResolvedStyle style) {
    if (geometry.text.isEmpty) return;
    final clip = worldClip;
    final bounds = geometry.estimatedBounds();
    if (clip != null && bounds.isNotEmpty && !bounds.intersects(clip)) {
      return;
    }
    final family = fonts.resolve(
      styleFont: geometry.fontFamily,
      bigFont: geometry.bigFontFamily,
      text: geometry.text,
    );
    texts.add(
      WorldTextItem(
        geometry: geometry,
        color: _colorFor(style),
        fontFamily: family,
        order: drawOrder,
        bounds: bounds,
        clip: clip,
      ),
    );
  }

  @override
  void image(ImageGeometry geometry, ResolvedStyle style) {
    final clip = worldClip;
    final bounds = Bounds2.fromPoints([
      geometry.origin,
      geometry.origin + geometry.uVector,
      geometry.origin + geometry.uVector + geometry.vVector,
      geometry.origin + geometry.vVector,
    ]);
    if (clip != null && bounds.isNotEmpty && !bounds.intersects(clip)) {
      return;
    }
    orderLog.add(
      WorldImageItem(geometry: geometry, order: drawOrder, clip: clip),
    );
  }
}

/// What a scene is being built for.
///
/// The same retained list feeds the live canvas, a raster plot and a vector
/// plot. Only two policies genuinely differ: a vector writer needs the fill
/// rings it cannot recover from a [ui.Path], and it draws its own viewport
/// frames instead of taking them from the scene.
enum SceneMode {
  interactive,
  raster,
  vector;

  bool get addViewportFrames => this != SceneMode.vector;
  bool get keepFillRings => this == SceneMode.vector;
}

/// Builds a [WorldScene] for one layout, or for a plot window inside it.
///
/// The scene is flattened at [reference]'s tolerance and collapse size. Its
/// geometry is in drawing coordinates, so the camera never changes what is in
/// the list — only how it is drawn.
class WorldSceneBuilder {
  WorldSceneBuilder({
    required this.palette,
    this.cache,
    ParagraphCache? paragraphs,
    this.fonts = const DrawingFontMap(),
    this.shxFonts = const ShxFontTable(),
    this.useBlockCache = true,
    this.simplifyPixels = 0.15,
    this.mode = SceneMode.interactive,
    this.drawOrder,
  }) : paragraphs = paragraphs ?? ParagraphCache();

  final AciPalette palette;
  final TessellationCache? cache;

  /// Explicit drawing order, by entity id, for callers that do not want to
  /// reorder a block's entity list.
  ///
  /// Imported `SORTENTSTABLE` order is folded into `BlockRecord.entityIds`
  /// when a drawing is read, so the normal path needs nothing here. A caller
  /// that keeps its own order (a preview, a plugin) can hand a sparse map in;
  /// every entity it does not name keeps bucket 0.
  final Map<int, int>? drawOrder;

  /// Lays out MTEXT columns from real advances, so this flatten wraps a note
  /// the way the plotted picture does. Without it a wrapped note breaks its
  /// lines at a different place on screen than in an export.
  final ParagraphCache paragraphs;

  final DrawingFontMap fonts;
  final ShxFontTable shxFonts;
  final double simplifyPixels;

  /// Output policy for this build. See [SceneMode].
  final SceneMode mode;

  /// Share flattened block definitions between INSERT instances.
  ///
  /// Off is useful for comparison and for a caller that deliberately wants
  /// every instance expanded in place.
  final bool useBlockCache;

  BlockDisplayCache? _blockCache;

  /// Block flattening shared by every insert of the same definition.
  BlockDisplayCache? get blockCache => _blockCache;

  static const double minimumPixelSize = 1.5;

  /// Flatten the retained scene this many times finer than the camera asks.
  /// A zoom-in in flight then still has real curves and small details instead
  /// of points, and the rebuild only has to correct the level of detail once
  /// the camera settles.
  static const double previewDetail = 4;

  /// A build stays usable while the camera is within this factor of the scale
  /// it was flattened for. Zooming out further is only a performance concern;
  /// zooming in further would expose the coarser curve tessellation.
  static const double maxZoomOut = 0.5;

  static double detailTolerance(
    CadViewport viewport, [
    double detail = previewDetail,
  ]) => viewport.tolerance / detail;

  static double detailMinExtent(
    CadViewport viewport, [
    double detail = previewDetail,
  ]) => viewport.pixelsToWorld(minimumPixelSize) / detail;

  /// Bounds of a layout when a caller did not hand in a plot window.
  ///
  /// A paper layout must use its sheet, not the model extents: those two are
  /// unrelated, and using the model extents can miss every paper entity and
  /// viewport on a large drawing.
  static Bounds2 _defaultBounds(CadDocument document, Layout layout) {
    if (layout.isModelSpace) return document.extents;
    final width = layout.paperWidth > 0 ? layout.paperWidth : 297.0;
    final height = layout.paperHeight > 0 ? layout.paperHeight : 210.0;
    return Bounds2(0, 0, width, height);
  }

  /// Flattens the whole layout, keeping the extra detail a moving camera needs.
  ///
  /// [detail] above one buys a scene that stays usable through a zoom-in; a
  /// one-shot plot passes 1 so it only pays for the resolution it will show.
  /// [buildBounds] limits the entities walked, which an export needs because
  /// its frame is usually much smaller than the drawing.
  WorldScene? build(
    CadDocument document,
    CadViewport reference, {
    Set<String>? onlyLayers,
    Set<int>? hiddenIds,
    bool plotLayers = false,
    double detail = previewDetail,
    Bounds2? buildBounds,
    Layout? layout,
  }) {
    final job = begin(
      document,
      reference,
      onlyLayers: onlyLayers,
      hiddenIds: hiddenIds,
      plotLayers: plotLayers,
      detail: detail,
      buildBounds: buildBounds,
      layout: layout,
    );
    if (job == null) return null;
    WorldScene? scene;
    while (scene == null) {
      scene = job.step(const Duration(days: 1));
    }
    return scene;
  }

  /// Starts a build that can be advanced a few milliseconds at a time.
  ///
  /// The renderer uses this to keep a large whole-drawing flatten off the
  /// critical frame. [build] runs the same job to completion for tests and
  /// non-interactive callers.
  WorldSceneBuildJob? begin(
    CadDocument document,
    CadViewport reference, {
    Set<String>? onlyLayers,
    Set<int>? hiddenIds,
    bool plotLayers = false,
    double detail = previewDetail,
    Bounds2? buildBounds,
    Layout? layout,
  }) {
    if (!reference.isUsable) return null;
    final targetLayout = layout ?? document.activeLayout;
    final extents =
        buildBounds ??
        (document.isEditingBlock
            ? document.extents
            : _defaultBounds(document, targetLayout));
    if (extents.isEmpty || !extents.isFinite) return null;

    final tolerance = detailTolerance(reference, detail);
    final minExtent = detailMinExtent(reference, detail);
    final sink = WorldSink(
      origin: extents.center,
      reference: reference,
      palette: palette,
      fonts: fonts,
      lineTypes: {
        for (final lineType in document.lineTypes.values)
          if (!lineType.isSolid) lineType.name: lineType.dashArray,
      },
      globalLineTypeScale:
          double.tryParse(document.headerVariables[r'$LTSCALE'] ?? '') ?? 1,
      simplifyPixels: simplifyPixels,
      keepFillRings: mode.keepFillRings,
    );
    if (!identical(_blockCache?.document, document) || !useBlockCache) {
      _blockCache = useBlockCache ? BlockDisplayCache(document) : null;
    }
    final blocks = _blockCache;
    final measureWidth = textMeasureOf(paragraphs, fonts);
    final spaces =
        Picker.spacesUnder(
              document,
              extents,
              tolerance: tolerance,
              minExtent: minExtent,
              measureWidth: measureWidth,
              shxFonts: shxFonts,
              query: buildBounds,
              pixelsPerUnit: 0,
              layout: targetLayout,
            )
            .map(
              (space) => LayoutSpace(
                blockName: space.blockName,
                query: space.query,
                context: blocks == null
                    ? space.context
                    : space.context.withBlocks(blocks),
                paperClip: space.paperClip,
                hiddenLayers: space.hiddenLayers,
              ),
            )
            .toList();
    return WorldSceneBuildJob._(
      builder: this,
      document: document,
      reference: reference,
      sink: sink,
      extents: extents,
      tolerance: tolerance,
      spaces: spaces,
      onlyLayers: onlyLayers,
      hiddenIds: hiddenIds,
      plotLayers: plotLayers,
      detail: detail,
      buildBounds: buildBounds,
      layout: targetLayout,
      addViewportFrames: mode.addViewportFrames,
    );
  }

  static List<WorldPass> _bucket(WorldSink sink) {
    final orders = <int>{
      for (final item in sink.orderLog)
        if (!_isEmptyPrimitive(item)) item.order,
      for (final item in sink.texts) item.order,
    }.toList()..sort();
    if (orders.isEmpty) return const [];
    return [
      for (final order in orders)
        WorldPass(
          order: order,
          items: [
            for (final item in sink.orderLog)
              if (item.order == order && !_isEmptyPrimitive(item)) item,
          ],
          texts: [
            for (final item in sink.texts)
              if (item.order == order) item,
          ],
        ),
    ];
  }

  /// A batch whose entities all collapsed still holds its slot in the log.
  static bool _isEmptyPrimitive(WorldPrimitive item) => switch (item) {
    WorldLineBatch(:final segmentCount) => segmentCount == 0,
    WorldPointBatch(:final points) => points.isEmpty,
    WorldFillBatch(:final ringCount) => ringCount == 0,
    WorldImageItem() => false,
  };
}

/// A resumable scene flatten.
///
/// Each [step] processes entities until its budget runs out. The sink is kept
/// alive between calls, so callers can spread a several-hundred-millisecond
/// build across frames without blocking the camera.
class WorldSceneBuildJob {
  WorldSceneBuildJob._({
    required WorldSceneBuilder builder,
    required this.document,
    required CadViewport reference,
    required WorldSink sink,
    required Bounds2 extents,
    required double tolerance,
    required List<LayoutSpace> spaces,
    required Set<String>? onlyLayers,
    required Set<int>? hiddenIds,
    required bool plotLayers,
    required double detail,
    Bounds2? buildBounds,
    required Layout layout,
    required bool addViewportFrames,
  }) : version = document.version,
       _spaceName = document.isEditingBlock
           ? document.currentBlockName
           : layout.blockName,
       _builder = builder,
       _reference = reference,
       _sink = sink,
       _extents = extents,
       _bucket = TessellationCache.toleranceBucket(tolerance),
       _spaces = spaces,
       _onlyLayers = onlyLayers,
       _hiddenIds = hiddenIds,
       _plotLayers = plotLayers,
       _detail = detail,
       _buildBounds = buildBounds,
       _layout = layout,
       _addViewportFrames = addViewportFrames;

  final WorldSceneBuilder _builder;
  final CadDocument document;

  /// [CadDocument.version] when the flatten started. The document is mutable,
  /// so reading it later would always match the current one; a job whose
  /// version no longer matches is flattening an outdated snapshot.
  final int version;

  /// Space the job started in. Read at finish, [CadDocument.currentBlockName]
  /// could name a layout the list does not hold.
  final String _spaceName;

  final CadViewport _reference;
  final WorldSink _sink;
  final Bounds2 _extents;
  final int _bucket;
  final List<LayoutSpace> _spaces;
  final Set<String>? _onlyLayers;
  final Set<int>? _hiddenIds;
  final bool _plotLayers;
  final double _detail;
  final Bounds2? _buildBounds;
  final Layout _layout;
  final bool _addViewportFrames;

  Duration _cpu = Duration.zero;
  int _spaceIndex = 0;
  bool _spaceStarted = false;
  List<CadEntity> _entities = const [];
  int _entityIndex = 0;
  Bounds2? _previousClip;
  int _drawn = 0;
  bool _framesAdded = false;
  int _maxOrder = 0;
  List<WorldLineBatch>? _indexList;
  int _indexAt = 0;
  WorldScene? _result;

  /// Entity position in a block, built once per block and reused by every
  /// window into it. A paper layout with several viewports asks the index for
  /// the same model block repeatedly.
  final Map<String, Map<int, int>> _positionsByBlock = {};

  /// Puts a spatial-index selection back into the block's draw order.
  ///
  /// The index answers "which entities are in this window", not "in what order
  /// they are painted"; without this a plot would stack fills by grid cell.
  List<CadEntity> _inDrawOrder(List<CadEntity> entities, String blockName) {
    if (entities.length < 2) return entities;
    final positions = _positionsByBlock.putIfAbsent(blockName, () {
      final ids = document.entityIdsOf(blockName) ?? const <int>[];
      return {for (var i = 0; i < ids.length; i++) ids[i]: i};
    });
    if (positions.isEmpty) return entities;
    return entities
      ..sort((a, b) => (positions[a.id] ?? 0).compareTo(positions[b.id] ?? 0));
  }

  CadViewport get reference => _reference;

  /// The layer, plot and hidden-entity inputs the job was started with.
  ///
  /// The renderer compares these with the current target before handing the
  /// job another slice: a list built for other inputs is not progress.
  Set<String>? get onlyLayers => _onlyLayers;
  Set<int>? get hiddenIds => _hiddenIds;
  bool get plotLayers => _plotLayers;

  /// Advances the build for at most [budget], returning the scene when done.
  WorldScene? step(Duration budget) {
    final result = _result;
    if (result != null) return result;
    final tick = Stopwatch()..start();
    while (_spaceIndex < _spaces.length) {
      final space = _spaces[_spaceIndex];
      if (!_spaceStarted) {
        _previousClip = _sink.worldClip;
        _sink.worldClip = space.paperClip ?? _buildBounds;
        // A paper viewport shows a window of another block, so ask that
        // block's index for the window instead of walking every model entity
        // once per viewport. The layout's own space is in draw order and is
        // walked whole; an export with a build window asks the index for that
        // window, so it does not pay for the whole drawing.
        _entities = space.paperClip == null && _buildBounds == null
            ? document.entitiesOf(space.blockName)
            : _inDrawOrder([
                for (final id
                    in document.indexFor(space.blockName).search(space.query))
                  ?document.entity(id),
              ], space.blockName);
        _entityIndex = 0;
        _spaceStarted = true;
      }
      while (_entityIndex < _entities.length) {
        _emit(space, _entities[_entityIndex++]);
        if (budget > Duration.zero && tick.elapsed >= budget) {
          _cpu += tick.elapsed;
          return null;
        }
      }
      _sink.worldClip = _previousClip;
      _spaceIndex++;
      _spaceStarted = false;
    }

    if (!_framesAdded) {
      _framesAdded = true;
      // Frames are chrome, not drawing content: they go on top of every
      // explicit order the document asked for.
      _sink.drawOrder = _maxOrder == 0 ? 0 : _maxOrder + 1;
      if (_addViewportFrames &&
          !document.isEditingBlock &&
          !_layout.isModelSpace &&
          _layout.viewports.isNotEmpty) {
        for (final window in _layout.viewports) {
          if (!window.isOn) continue;
          _sink.polyline(
            Float64List.fromList([
              window.paperBounds.minX,
              window.paperBounds.minY,
              window.paperBounds.maxX,
              window.paperBounds.minY,
              window.paperBounds.maxX,
              window.paperBounds.maxY,
              window.paperBounds.minX,
              window.paperBounds.maxY,
            ]),
            ResolvedStyle.fallback,
            closed: true,
          );
        }
      }
    }
    _indexList ??= _sink.lineBatches.values.toList();
    final batches = _indexList!;
    while (_indexAt < batches.length) {
      batches[_indexAt++].indexCells();
      if (budget > Duration.zero && tick.elapsed >= budget) {
        _cpu += tick.elapsed;
        return null;
      }
    }
    _cpu += tick.elapsed;
    final passes = WorldSceneBuilder._bucket(_sink);
    _result = WorldScene(
      viewport: _reference,
      origin: _extents.center,
      passes: passes,
      entityCount: _drawn,
      segmentCount: _sink.segmentCount,
      buildTime: _cpu,
      bounds: _extents,
      spaceName: _spaceName,
      previewDetail: _detail,
    );
    return _result;
  }

  void _emit(LayoutSpace space, CadEntity entity) {
    if (!entity.props.visible) return;
    if (_plotLayers) {
      if (_onlyLayers != null) {
        if (!_onlyLayers.contains(entity.props.layer)) return;
      } else if (!document.isLayerPlottable(entity.props.layer)) {
        return;
      }
    } else {
      if (!document.isLayerVisible(entity.props.layer)) return;
      if (_onlyLayers != null && !_onlyLayers.contains(entity.props.layer)) {
        return;
      }
    }
    if (_hiddenIds != null && _hiddenIds.contains(entity.id)) return;
    if (space.hidesLayer(entity.props.layer)) return;

    _sink.drawOrder = _builder.drawOrder?[entity.id] ?? 0;
    if (_sink.drawOrder > _maxOrder) _maxOrder = _sink.drawOrder;
    final context = space.context;
    final cache = _builder.cache;
    if (cache != null &&
        entity is! InsertEntity &&
        context.transform.isIdentity &&
        space.paperClip == null) {
      final cached = cache.lookup(
        entity,
        _bucket,
        minExtent: context.minExtent,
      );
      if (cached != null) {
        _sink.replay(cached);
      } else {
        final recorder = RecordingSink();
        entity.emit(context, TeeSink(_sink, recorder));
        cache.remember(entity, _bucket, recorder, minExtent: context.minExtent);
      }
    } else {
      entity.emit(context, _sink);
    }
    _drawn++;
  }
}

class _AtlasPlacement {
  const _AtlasPlacement({
    required this.rect,
    required this.transform,
    required this.color,
  });

  final ui.Rect rect;
  final ui.RSTransform transform;
  final ui.Color color;
}

/// Paints a [WorldScene] under any camera, with no scene rebuild.
class WorldScenePainter {
  WorldScenePainter({required ParagraphCache paragraphs})
    : _textPainter = TextRunPainter(paragraphs: paragraphs),
      _textAtlas = TextAtlas(
        paragraphs: paragraphs,
        fallbackFamily: const DrawingFontMap().latinFallback,
      );

  final TextRunPainter _textPainter;
  final TextAtlas _textAtlas;

  final ui.Paint _fillPaint = ui.Paint()
    ..style = ui.PaintingStyle.fill
    ..isAntiAlias = true;
  final ui.Paint _linePaint = ui.Paint()
    ..style = ui.PaintingStyle.stroke
    ..strokeCap = ui.StrokeCap.butt
    ..isAntiAlias = true;
  final ui.Paint _pointPaint = ui.Paint()
    ..style = ui.PaintingStyle.stroke
    ..strokeCap = ui.StrokeCap.round
    ..isAntiAlias = true;
  final List<TextItem> _textItems = [];
  final Map<ui.Image, List<_AtlasPlacement>> _atlasGroups = {};
  final ui.Paint _atlasPaint = ui.Paint()
    ..isAntiAlias = true
    ..filterQuality = ui.FilterQuality.low;

  /// Alignment decisions survive one plot frame to the next, as they did in
  /// the projected builder. A one-shot export starts fresh; a test that sweeps
  /// a zoom uses one painter to keep the hysteresis meaningful.
  final LineAligner _aligner = LineAligner();
  final BatchScratch _plotScratch = BatchScratch();

  /// Called when the atlas has more runs to render. The drawing layer should
  /// schedule one more frame; one page per frame keeps the warm-up off the
  /// critical path.
  void Function()? onNeedsPaint;

  /// Segments actually submitted by the last [paint], for diagnostics.
  int lastDrawnSegments = 0;
  int lastLineDrawCalls = 0;
  int _drawnSegments = 0;
  int _lineDrawCalls = 0;

  TextAtlas get textAtlas => _textAtlas;

  void dispose() {
    onNeedsPaint = null;
    _textAtlas.dispose();
  }

  /// Text smaller than this many logical pixels is a box while the camera is
  /// moving. Glyphs below four pixels are barely readable, and a sheet full of
  /// them is most of a zoom frame's cost.
  static const double motionTextPixels = 4;

  void paint(
    ui.Canvas canvas,
    WorldScene scene,
    CadViewport viewport, {
    double textPixels = minimumEmittedTextPixels,
    int maxTextDraws = 500,
    bool alignToPixels = false,
    bool exactText = false,
  }) {
    if (!viewport.isUsable) return;
    lastDrawnSegments = 0;
    lastLineDrawCalls = 0;
    _drawnSegments = 0;
    _lineDrawCalls = 0;
    final dpr =
        viewport.devicePixelRatio > 0 && viewport.devicePixelRatio.isFinite
        ? viewport.devicePixelRatio
        : 1.0;
    final pixels = viewport.pixels;
    final localVisible = Bounds2(
      viewport.visibleBounds.minX - scene.origin.x,
      viewport.visibleBounds.minY - scene.origin.y,
      viewport.visibleBounds.maxX - scene.origin.x,
      viewport.visibleBounds.maxY - scene.origin.y,
    );

    if (alignToPixels) {
      _paintAligned(canvas, scene, viewport, pixels, dpr, localVisible);
    } else {
      final fillPaint = _fillPaint;
      final linePaint = _linePaint;
      final pointPaint = _pointPaint;

      canvas.save();
      _applyWorldTransform(canvas, pixels, dpr, scene.origin);

      for (final pass in scene.passes) {
        for (final item in pass.items) {
          switch (item) {
            case WorldImageItem(:final geometry, :final clip):
              _withClip(canvas, clip, scene.origin, () {
                _paintImage(canvas, geometry, scene.origin, pixels);
              });
            case WorldFillBatch(:final key, :final path, :final bounds):
              if (!bounds.intersects(localVisible)) break;
              _withClip(canvas, key.clip, scene.origin, () {
                fillPaint.color = key.color;
                canvas.drawPath(path, fillPaint);
              });
            case WorldLineBatch(:final key, :final bounds):
              if (!bounds.intersects(localVisible)) break;
              final screenWidth = _screenLineWidth(
                key.lineWeight,
                viewport,
                pixels,
              );
              linePaint
                ..color = key.color
                ..strokeWidth =
                    (screenWidth <= 0 ? 1.0 : screenWidth) / pixels.scale;
              final dash = item.pattern;
              final useDashes =
                  dash != null &&
                  item.dashed.isNotEmpty &&
                  _dashesVisible(dash, viewport, pixels);
              _paintLineBatch(
                canvas,
                item,
                localVisible,
                linePaint,
                useDashes: useDashes,
              );
            case WorldPointBatch(:final key, :final bounds):
              if (!bounds.intersects(localVisible)) break;
              final base = _screenLineWidth(key.lineWeight, viewport, pixels);
              final width = (base <= 0 ? 1.0 : base) + pixels.fromLogical(2);
              pointPaint
                ..color = key.color
                ..strokeWidth = width / pixels.scale;
              canvas.drawRawPoints(
                ui.PointMode.points,
                item.points.view,
                pointPaint,
              );
          }
        }
      }

      canvas.restore();
    }
    lastDrawnSegments = _drawnSegments;
    lastLineDrawCalls = _lineDrawCalls;
    _paintTexts(
      canvas,
      scene,
      viewport,
      pixels,
      textPixels,
      maxTextDraws,
      exactText,
    );
  }

  static void _applyWorldTransform(
    ui.Canvas canvas,
    PixelSpace pixels,
    double dpr,
    Vec2 origin,
  ) {
    canvas.scale(1 / dpr);
    canvas.translate(pixels.xOf(origin.x), pixels.yOf(origin.y));
    canvas.scale(pixels.scale, -pixels.scale);
  }

  /// Runs [draw] clipped to [clip], which is in drawing coordinates while the
  /// canvas is offset by [origin].
  ///
  /// Lines are cut exactly when the scene is built. A fill, an image or a text
  /// run cannot be cut that way without changing its shape, so they carry the
  /// clip and are cut here — the same rule the vector writer follows.
  static void _withClip(
    ui.Canvas canvas,
    Bounds2? clip,
    Vec2 origin,
    void Function() draw,
  ) {
    if (clip == null) {
      draw();
      return;
    }
    canvas.save();
    canvas.clipRect(
      ui.Rect.fromLTRB(
        clip.minX - origin.x,
        clip.minY - origin.y,
        clip.maxX - origin.x,
        clip.maxY - origin.y,
      ),
    );
    draw();
    canvas.restore();
  }

  /// Draws a one-shot plot with pixel-grid alignment and overlap removal.
  ///
  /// The retained scene stays in drawing coordinates so a live camera can pan
  /// and zoom it, but a plot is a single frame: projecting it here lets the
  /// same aligned, de-duplicated linework the old projected builder produced
  /// go out without a second scene builder.
  void _paintAligned(
    ui.Canvas canvas,
    WorldScene scene,
    CadViewport viewport,
    PixelSpace pixels,
    double dpr,
    Bounds2 localVisible,
  ) {
    final aligned = _alignForPlot(scene, viewport, pixels, localVisible);

    final fillPaint = _fillPaint;
    final linePaint = _linePaint;
    final pointPaint = _pointPaint;
    for (final pass in scene.passes) {
      // Items alternate between drawing and screen space, so the transform is
      // switched only when the item type changes.
      var inWorld = false;
      var inScreen = false;

      void beginWorld() {
        if (inWorld) return;
        if (inScreen) {
          canvas.restore();
          inScreen = false;
        }
        canvas.save();
        _applyWorldTransform(canvas, pixels, dpr, scene.origin);
        inWorld = true;
      }

      void beginScreen() {
        if (inScreen) return;
        if (inWorld) {
          canvas.restore();
          inWorld = false;
        }
        canvas.save();
        canvas.scale(1 / dpr);
        inScreen = true;
      }

      for (final item in pass.items) {
        switch (item) {
          case WorldImageItem(:final geometry, :final clip):
            beginWorld();
            _withClip(canvas, clip, scene.origin, () {
              _paintImage(canvas, geometry, scene.origin, pixels);
            });
          case WorldFillBatch(:final key, :final path, :final bounds):
            if (!bounds.intersects(localVisible)) break;
            beginWorld();
            _withClip(canvas, key.clip, scene.origin, () {
              fillPaint.color = key.color;
              canvas.drawPath(path, fillPaint);
            });
          case WorldLineBatch(:final key):
            final projected = aligned.lines[item];
            if (projected == null) break;
            beginScreen();
            final screenWidth = _screenLineWidth(
              key.lineWeight,
              viewport,
              pixels,
            );
            linePaint
              ..color = key.color
              ..strokeWidth = screenWidth <= 0 ? 1.0 : screenWidth;
            _drawnSegments += projected.segmentCount;
            _lineDrawCalls++;
            canvas.drawRawPoints(
              ui.PointMode.lines,
              projected.vertices.view,
              linePaint,
            );
          case WorldPointBatch(:final key):
            final projected = aligned.points[item];
            if (projected == null) break;
            beginScreen();
            final base = _screenLineWidth(key.lineWeight, viewport, pixels);
            pointPaint
              ..color = key.color
              ..strokeWidth = (base <= 0 ? 1.0 : base) + pixels.fromLogical(2);
            canvas.drawRawPoints(
              ui.PointMode.points,
              projected.vertices.view,
              pointPaint,
            );
        }
      }
      if (inWorld || inScreen) canvas.restore();
    }
  }

  /// Projects, aligns and de-duplicates the linework for one plot frame.
  ///
  /// Kept separable so a test can count the aligned rows without rasterising a
  /// picture, and so the drawing path and the parity tests share one
  /// implementation.
  ({
    Map<WorldLineBatch, LineBatch> lines,
    Map<WorldPointBatch, PointBatch> points,
  })
  _alignForPlot(
    WorldScene scene,
    CadViewport viewport,
    PixelSpace pixels,
    Bounds2 localVisible,
  ) {
    final lineBatches = <WorldLineBatch, LineBatch>{};
    final pointBatches = <WorldPointBatch, PointBatch>{};
    final lines = <LineBatch>[];
    final points = <PointBatch>[];

    for (final pass in scene.passes) {
      for (final item in pass.items) {
        if (item is WorldLineBatch) {
          final batch = item;
          if (!batch.bounds.intersects(localVisible)) continue;
          final screenWidth = _screenLineWidth(
            batch.key.lineWeight,
            viewport,
            pixels,
          );
          final dash = batch.pattern;
          final useDashes =
              dash != null &&
              batch.dashed.isNotEmpty &&
              _dashesVisible(dash, viewport, pixels);
          final projected = _projectLineBatch(
            batch,
            scene.origin,
            pixels,
            screenWidth,
            useDashes: useDashes,
          );
          if (projected == null || projected.isEmpty) continue;
          lineBatches[batch] = projected;
          lines.add(projected);
        } else if (item is WorldPointBatch) {
          if (!item.bounds.intersects(localVisible)) continue;
          final projected = _projectPointBatch(item, scene.origin, pixels);
          if (projected.isEmpty) continue;
          pointBatches[item] = projected;
          points.add(projected);
        }
      }
    }

    _aligner.align(lines: lines, points: points, pixels: pixels);
    for (final batch in lines) {
      batch.removeOverlaps(_plotScratch);
    }
    return (lines: lineBatches, points: pointBatches);
  }

  /// Aligned line batches for tests that count pixel rows.
  @visibleForTesting
  List<LineBatch> alignLinesForTest(WorldScene scene, CadViewport viewport) {
    if (!viewport.isUsable) return const [];
    final pixels = viewport.pixels;
    final localVisible = Bounds2(
      viewport.visibleBounds.minX - scene.origin.x,
      viewport.visibleBounds.minY - scene.origin.y,
      viewport.visibleBounds.maxX - scene.origin.x,
      viewport.visibleBounds.maxY - scene.origin.y,
    );
    return _alignForPlot(
      scene,
      viewport,
      pixels,
      localVisible,
    ).lines.values.toList(growable: false);
  }

  static LineBatch? _projectLineBatch(
    WorldLineBatch batch,
    Vec2 origin,
    PixelSpace pixels,
    double screenWidth, {
    required bool useDashes,
  }) {
    final source = useDashes ? batch.dashed : batch.solid;
    if (source.isEmpty) return null;
    final projected = LineBatch(
      BatchKey(
        batch.key.color,
        screenWidth <= 0 ? 0 : screenWidth,
        order: batch.key.order,
      ),
    );
    final xy = source.view;
    final originX = pixels.xOf(origin.x);
    final originY = pixels.yOf(origin.y);
    final scale = pixels.scale;
    for (var i = 0; i + 3 < xy.length; i += 4) {
      projected.vertices.add4(
        originX + xy[i] * scale,
        originY - xy[i + 1] * scale,
        originX + xy[i + 2] * scale,
        originY - xy[i + 3] * scale,
      );
    }
    return projected.isEmpty ? null : projected;
  }

  static PointBatch _projectPointBatch(
    WorldPointBatch batch,
    Vec2 origin,
    PixelSpace pixels,
  ) {
    final projected = PointBatch(
      BatchKey(batch.key.color, 0, order: batch.key.order),
    );
    final xy = batch.points.view;
    final originX = pixels.xOf(origin.x);
    final originY = pixels.yOf(origin.y);
    final scale = pixels.scale;
    for (var i = 0; i + 1 < xy.length; i += 2) {
      projected.vertices.add2(
        originX + xy[i] * scale,
        originY - xy[i + 1] * scale,
      );
    }
    return projected;
  }

  /// Draws one line batch, using its world-space grid when the camera sees
  /// only a fraction of it.
  ///
  /// At overview zoom the batch is usually wholly visible and goes out in one
  /// call. Zoomed into a detail, only the cells under the viewport are copied
  /// out, so a sheet-sized batch does not make every frame pay for the whole
  /// drawing.
  void _paintLineBatch(
    ui.Canvas canvas,
    WorldLineBatch batch,
    Bounds2 visible,
    ui.Paint paint, {
    required bool useDashes,
  }) {
    final buffer = useDashes ? batch.dashed : batch.solid;
    if (buffer.isEmpty) return;
    final view = buffer.view;
    final cells = useDashes ? batch.dashedCells : batch.solidCells;
    if (cells == null || _mostlyVisible(batch.bounds, visible)) {
      _drawnSegments += view.length ~/ 4;
      _lineDrawCalls++;
      canvas.drawRawPoints(ui.PointMode.lines, view, paint);
      return;
    }
    final starts = cells.starts;
    final bounds = cells.bounds;
    for (var c = 0; c < bounds.length; c++) {
      final start = starts[c];
      final end = starts[c + 1];
      if (start == end || !bounds[c].intersects(visible)) continue;
      _drawnSegments += end - start;
      _lineDrawCalls++;
      canvas.drawRawPoints(
        ui.PointMode.lines,
        Float32List.sublistView(view, start * 4, end * 4),
        paint,
      );
    }
    final wideStart = starts[bounds.length];
    final wide = cells.wideBounds;
    if (wideStart < view.length ~/ 4 &&
        wide != null &&
        wide.intersects(visible)) {
      _drawnSegments += view.length ~/ 4 - wideStart;
      _lineDrawCalls++;
      canvas.drawRawPoints(
        ui.PointMode.lines,
        Float32List.sublistView(view, wideStart * 4, view.length),
        paint,
      );
    }
  }

  static bool _mostlyVisible(Bounds2 batch, Bounds2 visible) {
    if (visible.containsBox(batch)) return true;
    final area = batch.width * batch.height;
    if (area <= 0) return false;
    final viewArea = visible.width * visible.height;
    return viewArea >= area * 0.6;
  }

  void _paintTexts(
    ui.Canvas canvas,
    WorldScene scene,
    CadViewport viewport,
    PixelSpace pixels,
    double textPixels,
    int maxTextDraws,
    bool exactText,
  ) {
    final visible = viewport.visibleBounds;
    final items = _textItems..clear();
    final boxes = <ui.Color, ui.Path>{};
    final candidates = <(WorldTextItem, double)>[];
    final clipped = <(TextItem, ui.Rect)>[];
    final threshold = pixels.fromLogical(textPixels);
    void addBox(WorldTextItem item) {
      final color = item.color.withValues(alpha: 0.5);
      var rect = _placeholderRect(item.geometry, viewport);
      final clip = item.clip;
      if (clip != null) {
        // Boxes are drawn in logical pixels, unlike the glyph path below.
        final clipRect = _clipLogicalRect(clip, viewport);
        if (clipRect == null) return;
        rect = rect.intersect(clipRect);
        if (rect.isEmpty) return;
      }
      boxes.putIfAbsent(color, () => ui.Path()).addRect(rect);
    }

    for (final pass in scene.passes) {
      for (final item in pass.texts) {
        if (!item.bounds
            .inflated(viewport.pixelsToWorld(2))
            .intersects(visible)) {
          continue;
        }
        final clip = item.clip;
        if (clip != null && !item.bounds.intersects(clip)) continue;
        final pixelHeight = item.geometry.height * pixels.scale;
        if (pixelHeight < threshold) {
          addBox(item);
          continue;
        }
        candidates.add((item, pixelHeight));
      }
    }
    if (candidates.length > maxTextDraws) {
      // Keep the largest labels as type; the rest become quick-text boxes.
      // This is the same LOD trade-off as the size threshold, but it also
      // bounds a sheet that simply has a very large number of labels.
      candidates.sort((a, b) => b.$2.compareTo(a.$2));
      for (var i = maxTextDraws; i < candidates.length; i++) {
        addBox(candidates[i].$1);
      }
      candidates.length = maxTextDraws;
    }
    final dpr =
        viewport.devicePixelRatio > 0 && viewport.devicePixelRatio.isFinite
        ? viewport.devicePixelRatio
        : 1.0;
    final settled = textPixels <= minimumEmittedTextPixels + 1e-9;
    final watch = Stopwatch()..start();
    final sprites = <(TextItem, TextAtlasSprite?)>[];
    _textAtlas.beginFrame();
    for (final (item, pixelHeight) in candidates) {
      final geometry = item.geometry;
      final text = TextItem(
        text: geometry.text,
        origin: pixels.offsetOf(geometry.origin),
        pixelHeight: pixelHeight,
        rotation: -geometry.rotation,
        color: item.color,
        hAlign: geometry.hAlign.index,
        vAlign: geometry.vAlign.index,
        wrapWidth: geometry.rectangleWidth * pixels.scale,
        isMultiline: geometry.isMultiline,
        widthFactor: geometry.widthFactor,
        obliqueAngle: geometry.obliqueAngle,
        tracking: geometry.tracking,
        fontFamily: item.fontFamily,
        boxAnchor: geometry.anchor == TextAnchor.box,
        backwards: geometry.backwards,
        upsideDown: geometry.upsideDown,
        underline: geometry.underline,
        overline: geometry.overline,
        strike: geometry.strike,
        order: item.order,
      );
      final clip = item.clip;
      if (clip != null && !clip.containsBox(item.bounds)) {
        // The label is cut by a paper viewport edge. A sprite is one uniform
        // transform, so it cannot be clipped without splitting it; this run
        // goes through the paragraph painter inside a clip instead.
        final rect = _clipScreenRect(clip, pixels);
        if (rect != null) clipped.add((text, rect));
        continue;
      }
      TextAtlasSprite? sprite;
      if (!exactText && _atlasEligible(text)) {
        final allowCreate =
            settled &&
            watch.elapsedMicroseconds < atlasLayoutBudget.inMicroseconds &&
            _textAtlas.createdThisFrame < atlasNewRunsPerFrame;
        sprite = _textAtlas.tryObtain(
          text,
          fontFamily: text.fontFamily.isEmpty
              ? _textPainter.fontFamily
              : text.fontFamily,
          allowCreate: allowCreate,
        );
      }
      sprites.add((text, sprite));
    }
    if (settled && _textAtlas.hasPendingWork) _textAtlas.buildOnePage();

    _atlasGroups.clear();
    for (final (text, sprite) in sprites) {
      if (sprite != null && sprite.isReady) {
        final placement = _atlasPlacement(text, sprite);
        final image = sprite.image;
        if (placement != null && image != null) {
          _atlasGroups.putIfAbsent(image, () => []).add(placement);
          continue;
        }
      }
      items.add(text);
    }
    if (boxes.isNotEmpty) {
      final paint = ui.Paint()
        ..style = ui.PaintingStyle.fill
        ..isAntiAlias = true;
      for (final entry in boxes.entries) {
        paint.color = entry.key;
        canvas.drawPath(entry.value, paint);
      }
    }
    if (items.isNotEmpty) {
      canvas.save();
      canvas.scale(1 / dpr);
      for (final item in items) {
        _textPainter.paint(canvas, item, dpr, exactText: exactText);
      }
      canvas.restore();
    }
    if (clipped.isNotEmpty) {
      canvas.save();
      canvas.scale(1 / dpr);
      for (final (item, rect) in clipped) {
        canvas.save();
        canvas.clipRect(rect);
        _textPainter.paint(canvas, item, dpr, exactText: exactText);
        canvas.restore();
      }
      canvas.restore();
    }
    _paintAtlas(canvas, dpr);
    if (_textAtlas.hasPendingWork) onNeedsPaint?.call();
  }

  static const int atlasNewRunsPerFrame = 128;
  static const Duration atlasLayoutBudget = Duration(milliseconds: 4);

  /// Features that need the paragraph path: a shear, a reversed run or
  /// underlines are not a uniform sprite transform.
  static bool _atlasEligible(TextItem item) =>
      item.text.isNotEmpty &&
      !item.underline &&
      !item.overline &&
      !item.strike &&
      !item.backwards &&
      !item.upsideDown &&
      item.obliqueAngle.abs() <= 1e-9;

  _AtlasPlacement? _atlasPlacement(TextItem item, TextAtlasSprite sprite) {
    final scale = item.pixelHeight / sprite.band;
    if (!scale.isFinite || scale <= 0) return null;
    final width = (item.wrapWidth > 0
        ? item.wrapWidth
        : sprite.maxIntrinsicWidth * scale);
    final height = sprite.paragraphHeight * scale;
    final baseline = sprite.baseline * scale;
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
    final padding = sprite.padding * scale;
    final lx = dx - padding;
    final ly = dy - padding;
    final cos = math.cos(item.rotation);
    final sin = math.sin(item.rotation);
    return _AtlasPlacement(
      rect: sprite.rect,
      transform: ui.RSTransform(
        scale * cos,
        scale * sin,
        item.origin.dx + lx * cos - ly * sin,
        item.origin.dy + lx * sin + ly * cos,
      ),
      color: item.color,
    );
  }

  void _paintAtlas(ui.Canvas canvas, double dpr) {
    if (_atlasGroups.isEmpty) return;
    canvas.save();
    canvas.scale(1 / dpr);
    for (final group in _atlasGroups.entries) {
      final placements = group.value;
      if (placements.isEmpty) continue;
      final transforms = <ui.RSTransform>[];
      final rects = <ui.Rect>[];
      final colors = <ui.Color>[];
      for (final placement in placements) {
        transforms.add(placement.transform);
        rects.add(placement.rect);
        colors.add(placement.color);
      }
      canvas.drawAtlas(
        group.key,
        transforms,
        rects,
        colors,
        ui.BlendMode.dstIn,
        null,
        _atlasPaint,
      );
    }
    canvas.restore();
  }

  static ui.Rect _placeholderRect(TextGeometry geometry, CadViewport viewport) {
    final bounds = geometry.estimatedBounds();
    final a = viewport.toScreen(Vec2(bounds.minX, bounds.maxY));
    final b = viewport.toScreen(Vec2(bounds.maxX, bounds.minY));
    final rect = ui.Rect.fromPoints(a, b);
    final minimum = 1.0;
    return ui.Rect.fromLTRB(
      math.min(rect.left, rect.right),
      math.min(rect.top, rect.bottom),
      math.max(
        math.max(rect.left, rect.right),
        math.min(rect.left, rect.right) + minimum,
      ),
      math.max(
        math.max(rect.top, rect.bottom),
        math.min(rect.top, rect.bottom) + minimum,
      ),
    );
  }

  static ui.Rect? _clipScreenRect(Bounds2 clip, PixelSpace pixels) {
    final a = pixels.offsetOf(Vec2(clip.minX, clip.maxY));
    final b = pixels.offsetOf(Vec2(clip.maxX, clip.minY));
    final rect = ui.Rect.fromPoints(a, b);
    return rect.width > 0 && rect.height > 0 ? rect : null;
  }

  static ui.Rect? _clipLogicalRect(Bounds2 clip, CadViewport viewport) {
    final a = viewport.toScreen(Vec2(clip.minX, clip.maxY));
    final b = viewport.toScreen(Vec2(clip.maxX, clip.minY));
    final rect = ui.Rect.fromPoints(a, b);
    return rect.width > 0 && rect.height > 0 ? rect : null;
  }

  static bool _dashesVisible(
    List<double> pattern,
    CadViewport viewport,
    PixelSpace pixels,
  ) {
    var total = 0.0;
    for (final segment in pattern) {
      total += segment;
    }
    final screen = total * pixels.scale;
    return screen >= pixels.fromLogical(6) &&
        screen <=
            pixels.fromLogical(viewport.size.width + viewport.size.height);
  }

  static double _screenLineWidth(
    int lineWeight,
    CadViewport viewport,
    PixelSpace pixels,
  ) {
    final millimetres = LineWeight.toMillimetres(lineWeight);
    if (millimetres <= 0) return 0;
    final zoom = viewport.scale < 1 ? viewport.scale : 1.0;
    final width = millimetres / 25.4 * 96 * zoom * pixels.dpr;
    return width.isFinite && width >= 1 ? width : 0;
  }

  /// Draws the frame that stands in for a raster image.
  ///
  /// [origin] is the scene's local origin: the geometry is stored in drawing
  /// coordinates while the canvas is already translated by that origin.
  static void _paintImage(
    ui.Canvas canvas,
    ImageGeometry geometry,
    Vec2 origin,
    PixelSpace pixels,
  ) {
    final x = geometry.origin.x - origin.x;
    final y = geometry.origin.y - origin.y;
    final path = ui.Path()
      ..moveTo(x, y)
      ..relativeLineTo(geometry.uVector.x, geometry.uVector.y)
      ..relativeLineTo(geometry.vVector.x, geometry.vVector.y)
      ..relativeLineTo(-geometry.uVector.x, -geometry.uVector.y)
      ..close();
    canvas.drawPath(
      path,
      ui.Paint()
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 1 / pixels.scale
        ..color = const ui.Color(0x66FFFFFF),
    );
  }
}
