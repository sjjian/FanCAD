import 'dart:math' as math;
import 'dart:typed_data';

import 'package:fancad_core/fancad_core.dart';

import 'tessellation_cache.dart';
import 'text_cache.dart';
import 'text_painter.dart';
import 'viewport.dart';

/// One entity found under the cursor.
class PickHit {
  const PickHit({
    required this.entityId,
    required this.distance,
    required this.point,
  });

  final int entityId;

  /// Distance from the pick point to the entity, in screen pixels.
  final double distance;

  /// The closest point on the entity, in drawing coordinates.
  final Vec2 point;
}

/// A grip as it appears on the current layout.
class GripHit {
  const GripHit({
    required this.entityId,
    required this.gripIndex,
    required this.paperPoint,
    this.viewport,
    this.viewportIndex,
  });

  final int entityId;
  final int gripIndex;

  /// Grip location in the coordinates of the current layout.
  final Vec2 paperPoint;

  /// Set when this is a model-space grip seen through a paper window.
  final PaperViewport? viewport;

  /// Set when this grip belongs to a paper viewport frame.
  final int? viewportIndex;

  bool get isViewportFrame => viewportIndex != null;
}

/// Finds entities under a point or inside a window.
///
/// Picking runs against flattened geometry rather than against the analytic
/// definition of each entity. That costs a tessellation, but it means a new
/// entity type becomes pickable the moment it can be drawn, with no separate
/// hit-test implementation to keep consistent — and inconsistency between what
/// is drawn and what is selectable is the kind of bug users never forgive.
class Picker {
  const Picker({
    this.pickRadiusPixels = 6,
    this.cache,
    this.shxFonts = const ShxFontTable(),
    this.measureWidth,
    TextRunPainter? textPainter,
  }) : _painter = textPainter;

  /// The aperture, in pixels. Six is roughly what AutoCAD uses and what a
  /// mouse can be aimed at reliably.
  final double pickRadiusPixels;

  /// Shared with the drawing layer when the shell injects one. Hover and
  /// selection then replay flattened geometry instead of tessellating again.
  final TessellationCache? cache;

  /// Parsed SHX faces used when the tessellation cache misses.
  final ShxFontTable shxFonts;

  /// Advance width for MTEXT wrapping, from the same cache the drawing layer
  /// measures with. A wrapped column breaks its lines where the painter drew
  /// them, so a click lands on the line it looks like it is on.
  final TextMeasure? measureWidth;
  final TextRunPainter? _painter;
  static final _defaultTextPainter = TextRunPainter(
    paragraphs: ParagraphCache(),
  );
  TextRunPainter get _textPainter => _painter ?? _defaultTextPainter;

  static final _textIndexes =
      Expando<Expando<({int version, Map<String, SpatialIndex> blocks})>>();

  Iterable<int> entityCandidates(
    CadDocument document,
    LayoutSpace space,
  ) sync* {
    final drawingIndex = document.indexFor(space.blockName);
    final ids = drawingIndex.search(space.query);
    final byPicker = _textIndexes[document] ??=
        Expando<({int version, Map<String, SpatialIndex> blocks})>();
    var cached = byPicker[this];
    if (cached == null || cached.version != document.version) {
      cached = (version: document.version, blocks: <String, SpatialIndex>{});
      byPicker[this] = cached;
    }
    final textIndex = cached.blocks.putIfAbsent(
      space.blockName,
      () => _textOverflowIndex(document, space.blockName, drawingIndex),
    );
    yield* {...ids, ...textIndex.search(space.query)};
  }

  SpatialIndex _textOverflowIndex(
    CadDocument document,
    String blockName,
    SpatialIndex drawingIndex,
  ) {
    final context = document.emitContext(
      tolerance: document.defaultTolerance,
      measureWidth: measureWidth,
      shxFonts: shxFonts,
    );
    final entries = <int, Bounds2>{};
    for (final entity in document.entitiesOf(blockName)) {
      if (entity is! TextEntity && entity is! MTextEntity) continue;
      final sink = PolylineSink();
      entity.emit(context, sink);
      final textBounds = _textBoxOf(entity, sink);
      if (textBounds.isEmpty) continue;
      final indexed = drawingIndex.boundsOf(entity.id);
      if (indexed == null || !indexed.containsBox(textBounds)) {
        entries[entity.id] = textBounds;
      }
    }
    return SpatialIndex()..bulkLoad(entries);
  }

  /// The entity nearest [world], or null when nothing is within the aperture.
  PickHit? pickTopmost(
    CadDocument document,
    CadViewport viewport,
    Vec2 world, {
    bool Function(CadEntity entity)? filter,
  }) {
    final hits = pick(document, viewport, world, filter: filter);
    return hits.isEmpty ? null : hits.first;
  }

  /// Every entity within the aperture of [world], nearest first.
  ///
  /// Returning all of them is what allows cycling through overlapping geometry,
  /// which is essential in a dense drawing.
  List<PickHit> pick(
    CadDocument document,
    CadViewport viewport,
    Vec2 world, {
    bool Function(CadEntity entity)? filter,
  }) {
    final radius = viewport.pixelsToWorld(pickRadiusPixels);
    final aperture = Bounds2(
      world.x - radius,
      world.y - radius,
      world.x + radius,
      world.y + radius,
    );
    final tolerance = viewport.tolerance;
    final hits = <PickHit>[];

    for (final space in spacesUnder(
      document,
      aperture,
      tolerance: tolerance,
      measureWidth: measureWidth,
      shxFonts: shxFonts,
    )) {
      for (final id in entityCandidates(document, space)) {
        final entity = document.entity(id);
        if (entity == null) continue;
        if (!_isSelectable(document, entity)) continue;
        if (space.hidesLayer(entity.props.layer)) continue;
        if (filter != null && !filter(entity)) continue;

        final sink = PolylineSink();
        _emitEntity(entity, space.context, sink);
        final closest =
            _closestOn(sink, world, radius) ??
            _insideText(entity, sink, world) ??
            _insideRegion(entity, space, world);
        if (closest == null) continue;
        if (space.paperClip != null &&
            !space.paperClip!
                .inflated(radius)
                .containsPoint(closest.point.x, closest.point.y)) {
          continue;
        }
        hits.add(
          PickHit(
            entityId: id,
            distance: closest.distance * viewport.scale,
            point: closest.point,
          ),
        );
      }
    }

    // Nearest first; ties broken by draw order so the entity drawn last, and
    // therefore visually on top, wins.
    hits.sort((a, b) {
      final byDistance = a.distance.compareTo(b.distance);
      if (byDistance != 0) return byDistance;
      final orderA = document.entityIndexOf(a.entityId) ?? 0;
      final orderB = document.entityIndexOf(b.entityId) ?? 0;
      return orderB.compareTo(orderA);
    });
    return hits;
  }

  /// Entities inside or crossing a selection window.
  ///
  /// [crossing] is the AutoCAD distinction: a crossing window selects anything
  /// it touches, an enclosing window only what is wholly inside.
  List<int> pickWindow(
    CadDocument document,
    CadViewport viewport,
    Bounds2 window, {
    required bool crossing,
    bool Function(CadEntity entity)? filter,
  }) {
    final result = <int>[];
    final seen = <int>{};
    final tolerance = viewport.tolerance;

    for (final space in spacesUnder(
      document,
      window,
      tolerance: tolerance,
      measureWidth: measureWidth,
      shxFonts: shxFonts,
    )) {
      for (final id in entityCandidates(document, space)) {
        if (seen.contains(id)) continue;
        final entity = document.entity(id);
        if (entity == null) continue;
        if (!_isSelectable(document, entity)) continue;
        if (space.hidesLayer(entity.props.layer)) continue;
        if (filter != null && !filter(entity)) continue;

        final isText = entity is TextEntity || entity is MTextEntity;
        final sink = PolylineSink();
        if (isText) _emitEntity(entity, space.context, sink);
        final bounds = isText
            ? _textBoxOf(entity, sink)
            : document.boundsOfEntity(entity);
        if (bounds.isEmpty) continue;
        final paperBounds = isText || space.context.transform.isIdentity
            ? bounds
            : bounds.transformed(space.context.transform);
        if (!crossing) {
          // Enclosing selection can be decided from the bounding box alone.
          if (window.containsBox(paperBounds) && seen.add(id)) result.add(id);
          continue;
        }
        if (!window.intersects(paperBounds)) continue;
        // A bounding box overlap is not a real crossing: the window may sit in
        // the empty middle of a large circle. Check the geometry.
        if (!isText) _emitEntity(entity, space.context, sink);
        if ((isText || _crosses(sink, window)) && seen.add(id)) {
          result.add(id);
        }
      }
    }
    return result;
  }

  void _emitEntity(CadEntity entity, EmitContext context, GeometrySink sink) {
    emitInto(entity, context, sink, cache: cache);
  }

  /// Emits [entity] through [sink], replaying tessellation when [cache] has it.
  static void emitInto(
    CadEntity entity,
    EmitContext context,
    GeometrySink sink, {
    TessellationCache? cache,
  }) {
    // A block expansion belongs to the camera that produced it, so it cannot
    // be replayed from the camera-independent tessellation cache. A pick has
    // no query or pixel scale, which makes the expansion camera-free.
    final cameraBound =
        entity.emitsBlockContents &&
        (context.query != null || context.pixelsPerUnit > 0);
    if (cache != null && context.transform.isIdentity && !cameraBound) {
      final bucket = TessellationCache.toleranceBucket(context.tolerance);
      final cached = cache.lookup(entity, bucket, minExtent: context.minExtent);
      if (cached != null) {
        replayCachedPrimitives(sink, cached);
        return;
      }
      final recorder = RecordingSink();
      entity.emit(context.withoutClip(), TeeSink(sink, recorder));
      cache.remember(entity, bucket, recorder, minExtent: context.minExtent);
      return;
    }
    entity.emit(context, sink);
  }

  /// Paper-space entities, plus model-space entities seen through a viewport.
  static Iterable<LayoutSpace> spacesUnder(
    CadDocument document,
    Bounds2 paperBox, {
    required double tolerance,
    double minExtent = 0,
    TextMeasure? measureWidth,
    ShxFontTable shxFonts = const ShxFontTable(),
    double pixelsPerUnit = 0,
    Bounds2? query,
    Layout? layout,
  }) sync* {
    final target = layout ?? document.activeLayout;
    final blockName = document.isEditingBlock
        ? document.currentBlockName
        : target.blockName;
    if (document.isEditingBlock) {
      yield LayoutSpace(
        blockName: blockName,
        query: paperBox,
        context: document.emitContext(
          tolerance: tolerance,
          clip: paperBox,
          minExtent: minExtent,
          measureWidth: measureWidth,
          shxFonts: shxFonts,
          pixelsPerUnit: pixelsPerUnit,
          query: query,
        ),
      );
      return;
    }
    yield LayoutSpace(
      blockName: blockName,
      query: paperBox,
      context: document.emitContext(
        tolerance: tolerance,
        clip: paperBox,
        minExtent: minExtent,
        measureWidth: measureWidth,
        shxFonts: shxFonts,
        pixelsPerUnit: pixelsPerUnit,
        query: query,
      ),
    );
    if (target.isModelSpace) return;
    for (final viewport in target.viewports) {
      if (!viewport.isOn) continue;
      if (!viewport.paperBounds.intersects(paperBox)) continue;
      final inverse = viewport.paperToModel();
      if (inverse == null) continue;
      final scale = viewport.scale.abs();
      yield LayoutSpace(
        blockName: document.modelSpaceBlockName,
        query: paperBox.transformed(inverse),
        context: document.emitContext(
          tolerance: scale < 1e-12 ? tolerance : tolerance / scale,
          clip: viewport.modelWindow,
          transform: viewport.modelToPaper(),
          minExtent: minExtent,
          measureWidth: measureWidth,
          shxFonts: shxFonts,
          pixelsPerUnit: pixelsPerUnit,
          query: query,
        ),
        paperClip: viewport.paperBounds,
        hiddenLayers: {
          for (final name in viewport.frozenLayers) name.toLowerCase(),
        },
      );
    }
  }

  /// The box a note fills, for picking it away from its strokes.
  ///
  /// A SHX run emits strokes, so the aperture test only hit a glyph outline:
  /// hovering the gap between two letters, or between two lines, found
  /// nothing while the same note on the TTF path was picked by its box. The
  /// union of the emitted strokes is the box the reader sees.
  Bounds2 _textBoxOf(CadEntity entity, PolylineSink sink) {
    if (entity is! TextEntity && entity is! MTextEntity) {
      return const Bounds2.empty();
    }
    var box = const Bounds2.empty();
    for (final xy in sink.polylines) {
      if (xy.length < 2) continue;
      box = box.union(Bounds2.fromXY(xy));
    }
    for (final text in sink.texts) {
      box = box.union(_textPainter.modelBounds(text));
    }
    return box;
  }

  PolylineHit? _insideText(CadEntity entity, PolylineSink sink, Vec2 world) {
    final box = _textBoxOf(entity, sink);
    if (box.isEmpty || !box.containsPoint(world.x, world.y)) return null;
    return PolylineHit(world, 0, 0);
  }

  /// A REGION is picked anywhere inside it, not only on its outline.
  static PolylineHit? _insideRegion(
    CadEntity entity,
    LayoutSpace space,
    Vec2 world,
  ) {
    if (entity is! RegionEntity) return null;
    final transform = space.context.transform;
    Vec2 local;
    if (transform.isIdentity) {
      local = world;
    } else {
      final inverse = transform.inverted();
      if (inverse == null) return null;
      local = inverse.transform(world);
    }
    return entity.contains(local) ? PolylineHit(world, 0, 0) : null;
  }

  /// Picking follows the document's own selectability rule: a locked layer
  /// stays selectable so its objects can be inspected, but a transaction will
  /// refuse to change them.
  static bool _isSelectable(CadDocument document, CadEntity entity) =>
      document.isSelectable(entity);

  /// The closest point on the flattened geometry, or null when out of range.
  PolylineHit? _closestOn(PolylineSink sink, Vec2 target, double radius) {
    // A filled region is picked anywhere inside it, not only on its edge.
    for (final fill in sink.fills) {
      if (Intersect.polygonContains(fill, target)) {
        return PolylineHit(target, 0, 0);
      }
    }
    var best = radius;
    PolylineHit? bestHit;
    for (var i = 0; i < sink.polylines.length; i++) {
      final result = Intersect.closestPointOnPolyline(
        target,
        sink.polylines[i],
        closed: sink.closedFlags[i],
      );
      if (result != null && result.distance < best) {
        best = result.distance;
        bestHit = result;
      }
    }
    for (final point in sink.points) {
      final distance = point.distanceTo(target);
      if (distance < best) {
        best = distance;
        bestHit = PolylineHit(point, 0, distance);
      }
    }
    for (final text in sink.texts) {
      if (_textPainter.modelBounds(text).containsPoint(target.x, target.y)) {
        return PolylineHit(target, 0, 0);
      }
    }
    return bestHit;
  }

  bool _crosses(PolylineSink sink, Bounds2 window) {
    for (var i = 0; i < sink.polylines.length; i++) {
      if (Intersect.polylineCrossesRect(
        sink.polylines[i],
        window.minX,
        window.minY,
        window.maxX,
        window.maxY,
        closed: sink.closedFlags[i],
      )) {
        return true;
      }
    }
    for (final point in sink.points) {
      if (window.containsPoint(point.x, point.y)) return true;
    }
    for (final fill in sink.fills) {
      if (Intersect.polygonContains(fill, window.center)) return true;
    }
    for (final text in sink.texts) {
      if (_textPainter.modelBounds(text).intersects(window)) return true;
    }
    return false;
  }

  /// Re-emits [ids] in the coordinates of the current layout tab.
  ///
  /// Model-space entities are replayed through every on paper viewport, so a
  /// selection outline lands on the sheet instead of at the untransformed
  /// model point.
  static void emitInActiveLayout(
    CadDocument document,
    Iterable<int> ids,
    GeometrySink sink, {
    required double tolerance,
    Bounds2? visible,
    TessellationCache? cache,
    ShxFontTable shxFonts = const ShxFontTable(),
    TextMeasure? measureWidth,
    void Function(Bounds2? bounds)? onClip,
  }) {
    final layout = document.activeLayout;
    for (final id in ids) {
      final entity = document.entity(id);
      if (entity == null || !entity.props.visible) continue;
      if (!document.isLayerVisible(entity.props.layer)) continue;
      if (document.isEditingBlock) {
        if (document.ownerOf(id) != document.currentBlockName) continue;
        onClip?.call(null);
        emitInto(
          entity,
          document.emitContext(
            tolerance: tolerance,
            clip: visible,
            shxFonts: shxFonts,
            measureWidth: measureWidth,
          ),
          sink,
          cache: cache,
        );
        continue;
      }
      final owner = document.ownerOf(id) ?? document.modelSpaceBlockName;
      final onSheet = layout.isModelSpace || owner == layout.blockName;
      if (onSheet) {
        onClip?.call(null);
        emitInto(
          entity,
          document.emitContext(
            tolerance: tolerance,
            clip: visible,
            shxFonts: shxFonts,
            measureWidth: measureWidth,
          ),
          sink,
          cache: cache,
        );
        continue;
      }
      if (owner != document.modelSpaceBlockName) continue;
      for (final viewport in layout.viewports) {
        if (!viewport.isOn) continue;
        if (viewport.hidesLayer(entity.props.layer)) continue;
        if (visible != null && !viewport.paperBounds.intersects(visible)) {
          continue;
        }
        final scale = viewport.scale.abs();
        onClip?.call(viewport.paperBounds);
        emitInto(
          entity,
          document.emitContext(
            tolerance: scale < 1e-12 ? tolerance : tolerance / scale,
            clip: viewport.modelWindow,
            transform: viewport.modelToPaper(),
            shxFonts: shxFonts,
            measureWidth: measureWidth,
          ),
          sink,
          cache: cache,
        );
      }
    }
  }

  /// The paper viewport whose frame is under [world], or null.
  ///
  /// The interior is left to model-space picking so a click inside the
  /// window still selects a line. Only the border is a viewport hit.
  int? pickViewportFrame(
    CadDocument document,
    CadViewport viewport,
    Vec2 world, {
    double radiusPixels = 6,
  }) {
    final layout = document.activeLayout;
    if (layout.isModelSpace || document.isEditingBlock) return null;
    final radius = viewport.pixelsToWorld(radiusPixels);
    var best = radius;
    int? found;
    for (var i = 0; i < layout.viewports.length; i++) {
      final window = layout.viewports[i];
      final distance = _distanceToRectEdge(world, window.paperBounds);
      if (distance <= best) {
        best = distance;
        found = i;
      }
    }
    return found;
  }

  /// Frame grips of selected paper viewports.
  List<GripHit> displayViewportGrips(
    CadDocument document,
    Iterable<int> viewportIndices,
  ) {
    final layout = document.activeLayout;
    if (layout.isModelSpace || document.isEditingBlock) return const [];
    final result = <GripHit>[];
    for (final index in viewportIndices) {
      if (index < 0 || index >= layout.viewports.length) continue;
      final window = layout.viewports[index];
      final local = window.grips();
      for (var i = 0; i < local.length; i++) {
        result.add(
          GripHit(
            entityId: -1,
            gripIndex: i,
            paperPoint: local[i],
            viewportIndex: index,
          ),
        );
      }
    }
    return result;
  }

  static double _distanceToRectEdge(Vec2 point, Bounds2 box) {
    final clampedX = point.x.clamp(box.minX, box.maxX);
    final clampedY = point.y.clamp(box.minY, box.maxY);
    final dx = point.x - clampedX;
    final dy = point.y - clampedY;
    if (dx != 0 || dy != 0) {
      return math.sqrt(dx * dx + dy * dy);
    }
    return math.min(
      math.min(point.x - box.minX, box.maxX - point.x),
      math.min(point.y - box.minY, box.maxY - point.y),
    );
  }

  /// Grips of [entityIds] in the coordinates of the current layout.
  ///
  /// Model-space grips are mapped through every on paper viewport that
  /// actually shows them, so a stretch on a layout tab aims at the square
  /// the user can see rather than at the untransformed model point.
  List<GripHit> displayGrips(CadDocument document, Iterable<int> entityIds) {
    final result = <GripHit>[];
    final layout = document.activeLayout;
    for (final id in entityIds) {
      final entity = document.entity(id);
      if (entity == null) continue;
      // A locked layer can be selected and inspected, but its objects have no
      // editable grips; showing them would promise an edit the transaction
      // refuses.
      if (!document.isLayerEditable(entity.props.layer)) continue;
      final owner = document.ownerOf(id);
      final local = entity.grips();
      if (local.isEmpty) continue;

      final onActiveSheet = layout.isModelSpace || owner == layout.blockName;
      if (onActiveSheet) {
        for (var i = 0; i < local.length; i++) {
          result.add(GripHit(entityId: id, gripIndex: i, paperPoint: local[i]));
        }
        continue;
      }
      if (owner != document.modelSpaceBlockName) continue;

      for (final viewport in layout.viewports) {
        if (!viewport.isOn) continue;
        if (viewport.hidesLayer(entity.props.layer)) continue;
        final toPaper = viewport.modelToPaper();
        for (var i = 0; i < local.length; i++) {
          final paper = toPaper.transform(local[i]);
          if (!viewport.paperBounds.containsPoint(paper.x, paper.y)) {
            continue;
          }
          result.add(
            GripHit(
              entityId: id,
              gripIndex: i,
              paperPoint: paper,
              viewport: viewport,
            ),
          );
        }
      }
    }
    return result;
  }

  /// The grip of [entity] nearest [world], or -1.
  int pickGrip(
    CadDocument document,
    CadEntity entity,
    CadViewport viewport,
    Vec2 world, {
    double radiusPixels = 8,
  }) =>
      pickGripAmong(
        document,
        [entity.id],
        viewport,
        world,
        radiusPixels: radiusPixels,
      )?.gripIndex ??
      -1;

  /// The grip nearest [world] across several entities.
  GripHit? pickGripAmong(
    CadDocument document,
    Iterable<int> entityIds,
    CadViewport viewport,
    Vec2 world, {
    double radiusPixels = 8,
    Iterable<int> viewportIndices = const [],
  }) {
    final radius = viewport.pixelsToWorld(radiusPixels);
    var best = radius;
    GripHit? result;
    for (final grip in [
      ...displayGrips(document, entityIds),
      ...displayViewportGrips(document, viewportIndices),
    ]) {
      final distance = grip.paperPoint.distanceTo(world);
      if (distance < best) {
        best = distance;
        result = grip;
      }
    }
    return result;
  }

  /// Flattened geometry of [entityId], for snapping and measurement.
  static PolylineSink flatten(
    CadDocument document,
    int entityId, {
    required double tolerance,
    Bounds2? clip,
  }) {
    final sink = PolylineSink();
    final entity = document.entity(entityId);
    if (entity == null) return sink;
    entity.emit(document.emitContext(tolerance: tolerance, clip: clip), sink);
    return sink;
  }

  /// The total length of the flattened geometry of an entity, for the status
  /// bar and for the AI's measurement tool.
  static double lengthOf(PolylineSink sink) {
    var total = 0.0;
    for (var i = 0; i < sink.polylines.length; i++) {
      total += _polylineLength(sink.polylines[i], closed: sink.closedFlags[i]);
    }
    return total;
  }

  static double _polylineLength(Float64List xy, {required bool closed}) {
    var total = 0.0;
    final count = xy.length ~/ 2;
    for (var i = 0; i + 1 < count; i++) {
      total += Vec2(
        xy[i * 2],
        xy[i * 2 + 1],
      ).distanceTo(Vec2(xy[(i + 1) * 2], xy[(i + 1) * 2 + 1]));
    }
    if (closed && count > 2) {
      total += Vec2(
        xy[(count - 1) * 2],
        xy[(count - 1) * 2 + 1],
      ).distanceTo(Vec2(xy[0], xy[1]));
    }
    return total;
  }
}

/// One space that can contribute geometry under a paper-space query.
///
/// Model space is just the active block. A paper layout also yields a query
/// per viewport, with a transform that puts model entities onto the sheet.
class LayoutSpace {
  const LayoutSpace({
    required this.blockName,
    required this.query,
    required this.context,
    this.paperClip,
    this.hiddenLayers = const {},
  });

  final String blockName;
  final Bounds2 query;
  final EmitContext context;

  /// When set, a hit must land inside this paper rectangle.
  final Bounds2? paperClip;

  /// Lower-case layer names frozen in this viewport.
  final Set<String> hiddenLayers;

  bool hidesLayer(String layer) =>
      hiddenLayers.isNotEmpty && hiddenLayers.contains(layer.toLowerCase());
}
