import 'package:fancad_core/fancad_core.dart';

/// Flattens one entity into overlay polylines, for a command preview.
///
/// The same helper serves every command that ghosts existing geometry, so a
/// preview and the entity it predicts are tessellated the same way.
List<OverlayShape> previewOutline(
  CadDocument document,
  CadEntity entity, {
  double tolerance = 0.05,
  ShxFontTable shxFonts = const ShxFontTable(),
}) {
  final sink = PolylineSink();
  entity.emit(
    document.emitContext(tolerance: tolerance, shxFonts: shxFonts),
    sink,
  );
  return overlayOutlinesOf(sink);
}

/// The entities named by [ids] that still exist in [document].
List<CadEntity> previewEntities(CadDocument document, Iterable<int> ids) => [
  for (final id in ids)
    if (document.entity(id) case final CadEntity entity) entity,
];

/// Flattens the entities named by [ids] into overlay polylines.
List<OverlayShape> previewOutlines(CadDocument document, Iterable<int> ids) => [
  for (final entity in previewEntities(document, ids))
    ...previewOutline(document, entity),
];
