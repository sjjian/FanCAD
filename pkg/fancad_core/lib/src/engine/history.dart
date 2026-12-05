import 'package:meta/meta.dart';

import '../geometry/matrix.dart';
import '../geometry/vector.dart';
import '../model/document/block_record.dart';
import '../model/document/layout.dart';
import '../model/entity/entity.dart';
import '../model/style.dart';
import 'change.dart';
import 'document.dart';
import 'operations/dimensions.dart';

/// Who produced a change. Surfaced in the undo list and used to decide whether
/// a change needs user approval before it is applied.
enum ChangeSource {
  /// Direct interaction: a tool, a grip drag, a property edit.
  user,

  /// A command invoked from the command line or command palette.
  command,

  /// A saved extension or an unsaved snippet running on the script worker.
  extension,

  /// An AI agent turn.
  ai,

  /// An MCP client attached to this process.
  mcp,

  /// Reading a file. Never recorded on the undo stack.
  importer,
}

/// The smallest unit of document mutation.
///
/// Every patch knows how to apply itself and how to build its own inverse.
/// This is what makes undo, AI change previews and extension runs share one
/// mechanism: a preview is a patch list that has not been applied yet, and undo
/// is the inverted list.
@immutable
sealed class Patch {
  const Patch();

  /// Mutates [document] and reports what moved.
  DocumentChange applyTo(CadDocument document);

  /// The patch that undoes this one. Must be computed *before* [applyTo] runs,
  /// because it captures the prior state.
  Patch inverse(CadDocument document);

  /// A short human-readable description, used by the undo list and by the AI
  /// change preview.
  String describe();
}

/// Adds an entity at a specific position in a block's draw order.
final class AddEntityPatch extends Patch {
  const AddEntityPatch({
    required this.entity,
    required this.blockName,
    this.index,
  });

  final CadEntity entity;
  final String blockName;
  final int? index;

  @override
  DocumentChange applyTo(CadDocument document) {
    document.insertEntity(entity, blockName: blockName, index: index);
    return DocumentChange(added: [entity.id]);
  }

  @override
  Patch inverse(CadDocument document) =>
      RemoveEntityPatch(entity: entity, blockName: blockName, index: index);

  @override
  String describe() => 'Add ${entity.kind.name}';
}

/// Removes an entity, remembering enough to put it back exactly.
final class RemoveEntityPatch extends Patch {
  const RemoveEntityPatch({
    required this.entity,
    required this.blockName,
    this.index,
  });

  final CadEntity entity;
  final String blockName;
  final int? index;

  @override
  DocumentChange applyTo(CadDocument document) {
    document.removeEntity(entity.id);
    return DocumentChange(removed: [entity.id]);
  }

  @override
  Patch inverse(CadDocument document) =>
      AddEntityPatch(entity: entity, blockName: blockName, index: index);

  @override
  String describe() => 'Erase ${entity.kind.name}';
}

/// Replaces an entity with a new version of itself.
final class ModifyEntityPatch extends Patch {
  const ModifyEntityPatch({required this.before, required this.after});

  final CadEntity before;
  final CadEntity after;

  @override
  DocumentChange applyTo(CadDocument document) {
    document.replaceEntity(after);
    return DocumentChange(modified: [after.id]);
  }

  @override
  Patch inverse(CadDocument document) =>
      ModifyEntityPatch(before: after, after: before);

  @override
  String describe() => before.props == after.props
      ? 'Modify ${after.kind.name}'
      : 'Change properties of ${after.kind.name}';
}

/// Creates or updates a layer definition.
final class PutLayerPatch extends Patch {
  const PutLayerPatch(this.layer);

  final LayerDef layer;

  @override
  DocumentChange applyTo(CadDocument document) {
    document.putLayer(layer);
    return const DocumentChange(tablesChanged: true);
  }

  @override
  Patch inverse(CadDocument document) {
    final previous = document.layer(layer.name);
    return previous == null
        ? RemoveLayerPatch(layer.name, layer)
        : PutLayerPatch(previous);
  }

  @override
  String describe() => 'Layer "${layer.name}"';
}

/// Deletes a layer definition.
final class RemoveLayerPatch extends Patch {
  const RemoveLayerPatch(this.name, this.previous);

  final String name;
  final LayerDef previous;

  @override
  DocumentChange applyTo(CadDocument document) {
    document.removeLayer(name);
    return const DocumentChange(tablesChanged: true);
  }

  @override
  Patch inverse(CadDocument document) => PutLayerPatch(previous);

  @override
  String describe() => 'Delete layer "$name"';
}

/// Renames a layer and every reference to it.
///
/// Entity property edits are recorded on the same patch so entity props on
/// locked layers move too; a rename is a table migration, not an editable
/// geometry change. The inverse swaps the names, which restores both the table
/// entry and the entity props.
final class RenameLayerPatch extends Patch {
  const RenameLayerPatch(this.from, this.to);

  final String from;
  final String to;

  @override
  DocumentChange applyTo(CadDocument document) {
    final layer = document.layer(from);
    if (layer == null) return const DocumentChange();
    document.removeLayer(from);
    document.putLayer(layer.copyWith(name: to));
    final moved = <int>[];
    for (final entity in document.entities.toList()) {
      if (entity.props.layer != from) continue;
      document.replaceEntity(
        entity.withProps(entity.props.copyWith(layer: to)),
      );
      moved.add(entity.id);
    }
    if (document.currentLayer == from) document.currentLayer = to;
    return DocumentChange(modified: moved, tablesChanged: true);
  }

  @override
  Patch inverse(CadDocument document) => RenameLayerPatch(to, from);

  @override
  String describe() => 'Rename layer "$from" to "$to"';
}

/// Creates or updates a line type definition.
final class PutLineTypePatch extends Patch {
  const PutLineTypePatch(this.lineType, this.previous);

  final LineTypeDef lineType;
  final LineTypeDef? previous;

  @override
  DocumentChange applyTo(CadDocument document) {
    document.putLineType(lineType);
    return const DocumentChange(tablesChanged: true);
  }

  @override
  Patch inverse(CadDocument document) =>
      PutLineTypePatch(previous ?? LineTypeDef(name: lineType.name), lineType);

  @override
  String describe() => 'Line type "${lineType.name}"';
}

/// Creates or updates a text style definition.
final class PutTextStylePatch extends Patch {
  const PutTextStylePatch(this.style, this.previous);

  final TextStyleDef style;
  final TextStyleDef? previous;

  @override
  DocumentChange applyTo(CadDocument document) {
    document.putTextStyle(style);
    return const DocumentChange(tablesChanged: true);
  }

  @override
  Patch inverse(CadDocument document) => previous == null
      ? RemoveTextStylePatch(style.name, style)
      : PutTextStylePatch(previous!, style);

  @override
  String describe() => 'Text style "${style.name}"';
}

/// Deletes a text style definition.
final class RemoveTextStylePatch extends Patch {
  const RemoveTextStylePatch(this.name, this.previous);

  final String name;
  final TextStyleDef previous;

  @override
  DocumentChange applyTo(CadDocument document) {
    document.removeTextStyle(name);
    return const DocumentChange(tablesChanged: true);
  }

  @override
  Patch inverse(CadDocument document) => PutTextStylePatch(previous, null);

  @override
  String describe() => 'Delete text style "$name"';
}

/// Creates or updates a dimension style definition.
final class PutDimStylePatch extends Patch {
  const PutDimStylePatch(this.style, this.previous);

  final DimStyleDef style;
  final DimStyleDef? previous;

  @override
  DocumentChange applyTo(CadDocument document) {
    document.putDimStyle(style);
    return const DocumentChange(tablesChanged: true);
  }

  @override
  Patch inverse(CadDocument document) => previous == null
      ? RemoveDimStylePatch(style.name, style)
      : PutDimStylePatch(previous!, style);

  @override
  String describe() => 'Dimension style "${style.name}"';
}

/// Deletes a dimension style definition.
final class RemoveDimStylePatch extends Patch {
  const RemoveDimStylePatch(this.name, this.previous);

  final String name;
  final DimStyleDef previous;

  @override
  DocumentChange applyTo(CadDocument document) {
    document.removeDimStyle(name);
    return const DocumentChange(tablesChanged: true);
  }

  @override
  Patch inverse(CadDocument document) => PutDimStylePatch(previous, null);

  @override
  String describe() => 'Delete dimension style "$name"';
}

/// Creates or updates a block definition.
///
/// [block.entityIds] must already exist; this patch never creates or deletes
/// entities. Undoing a brand-new block therefore drops the definition without
/// touching its members, and undoing a replacement restores the previous one.
final class PutBlockPatch extends Patch {
  const PutBlockPatch(this.block, this.previous);

  final BlockRecord block;
  final BlockRecord? previous;

  @override
  DocumentChange applyTo(CadDocument document) {
    document.putBlock(block);
    return const DocumentChange(structureChanged: true);
  }

  @override
  Patch inverse(CadDocument document) => previous == null
      ? DropBlockPatch(block)
      : PutBlockPatch(previous!, block);

  @override
  String describe() => 'Block "${block.name}"';
}

/// Deletes a block definition together with the entities it owns.
final class RemoveBlockPatch extends Patch {
  const RemoveBlockPatch(this.name, this.previous, {this.entities = const []});

  final String name;
  final BlockRecord previous;
  final List<CadEntity> entities;

  @override
  DocumentChange applyTo(CadDocument document) {
    document.removeBlock(name);
    return DocumentChange(removed: previous.entityIds, structureChanged: true);
  }

  @override
  Patch inverse(CadDocument document) => RestoreBlockPatch(previous, entities);

  @override
  String describe() => 'Delete block "$name"';
}

/// Puts back a block and every entity it owned.
final class RestoreBlockPatch extends Patch {
  const RestoreBlockPatch(this.block, this.entities);

  final BlockRecord block;
  final List<CadEntity> entities;

  @override
  DocumentChange applyTo(CadDocument document) {
    document.putBlock(block.copyWith(entityIds: const []));
    for (final entity in entities) {
      document.insertEntity(entity, blockName: block.name);
    }
    return DocumentChange(
      added: entities.map((entity) => entity.id).toList(),
      structureChanged: true,
    );
  }

  @override
  Patch inverse(CadDocument document) =>
      RemoveBlockPatch(block.name, block, entities: entities);

  @override
  String describe() => 'Restore block "${block.name}"';
}

/// Drops a block definition without deleting the entities it named.
///
/// The inverse of creating a block that did not exist before. The members
/// predate the definition — they were merely re-parented — so undoing must not
/// remove them the way [RemoveBlockPatch] does. [RestoreBlockPatch] stays the
/// counterpart of [RemoveBlockPatch], where the block did own its entities.
final class DropBlockPatch extends Patch {
  const DropBlockPatch(this.block);

  final BlockRecord block;

  @override
  DocumentChange applyTo(CadDocument document) {
    document.dropBlock(block.name);
    return const DocumentChange(structureChanged: true);
  }

  @override
  Patch inverse(CadDocument document) => PutBlockPatch(block, null);

  @override
  String describe() => 'Drop block "${block.name}"';
}

/// Sets a header variable such as `$LTSCALE` or `$INSUNITS`.
final class HeaderVariablePatch extends Patch {
  const HeaderVariablePatch(this.key, this.value, this.previous);

  final String key;
  final String value;
  final String? previous;

  @override
  DocumentChange applyTo(CadDocument document) {
    document.setHeaderVariable(key, value);
    return const DocumentChange(tablesChanged: true);
  }

  @override
  Patch inverse(CadDocument document) =>
      HeaderVariablePatch(key, previous ?? '', value);

  @override
  String describe() => 'Set $key = $value';
}

/// Changes the layer that new entities are created on.
///
/// Patched rather than set directly so that undoing a "new layer" command also
/// puts the current layer back; otherwise undo would leave the drawing pointing
/// at a layer that no longer exists.
final class CurrentLayerPatch extends Patch {
  const CurrentLayerPatch(this.name, this.previous);

  final String name;
  final String previous;

  @override
  DocumentChange applyTo(CadDocument document) {
    document.currentLayer = name;
    return const DocumentChange(tablesChanged: true);
  }

  @override
  Patch inverse(CadDocument document) => CurrentLayerPatch(previous, name);

  @override
  String describe() => 'Set current layer to "$name"';
}

/// Switches the style new dimensions are created with.
final class CurrentDimStylePatch extends Patch {
  const CurrentDimStylePatch(this.name, this.previous);

  final String name;
  final String previous;

  @override
  DocumentChange applyTo(CadDocument document) {
    document.currentDimStyle = name;
    return const DocumentChange(tablesChanged: true);
  }

  @override
  Patch inverse(CadDocument document) => CurrentDimStylePatch(previous, name);

  @override
  String describe() => 'Set current dimension style to "$name"';
}

/// Switches the style new text is created with.
final class CurrentTextStylePatch extends Patch {
  const CurrentTextStylePatch(this.name, this.previous);

  final String name;
  final String previous;

  @override
  DocumentChange applyTo(CadDocument document) {
    document.currentTextStyle = name;
    return const DocumentChange(tablesChanged: true);
  }

  @override
  Patch inverse(CadDocument document) => CurrentTextStylePatch(previous, name);

  @override
  String describe() => 'Set current text style to "$name"';
}

final class ActiveLayoutPatch extends Patch {
  const ActiveLayoutPatch(this.name, this.previous);

  final String name;
  final String previous;

  @override
  DocumentChange applyTo(CadDocument document) {
    document.setActiveLayout(name);
    return const DocumentChange(structureChanged: true);
  }

  @override
  Patch inverse(CadDocument document) => ActiveLayoutPatch(previous, name);

  @override
  String describe() => 'Switch to layout "$name"';
}

/// Creates or replaces a layout tab.
final class PutLayoutPatch extends Patch {
  const PutLayoutPatch(this.layout, {this.activate = false});

  final Layout layout;

  /// Restores the active tab when undoing a layout deletion.
  final bool activate;

  @override
  DocumentChange applyTo(CadDocument document) {
    document.addLayout(layout);
    if (activate) document.setActiveLayout(layout.name);
    return const DocumentChange(structureChanged: true);
  }

  @override
  Patch inverse(CadDocument document) {
    for (final existing in document.layouts) {
      if (existing.name == layout.name) {
        return PutLayoutPatch(
          existing,
          activate: document.activeLayoutName == layout.name,
        );
      }
    }
    return RemoveLayoutPatch(layout, wasActive: activate);
  }

  @override
  String describe() => 'Layout "${layout.name}"';
}

/// Drops a paper layout tab.
final class RemoveLayoutPatch extends Patch {
  const RemoveLayoutPatch(this.previous, {this.wasActive = false});

  final Layout previous;

  /// Whether the removed tab was active, so undo can put it back.
  final bool wasActive;

  @override
  DocumentChange applyTo(CadDocument document) {
    document.removeLayout(previous.name);
    return const DocumentChange(structureChanged: true);
  }

  @override
  Patch inverse(CadDocument document) =>
      PutLayoutPatch(previous, activate: wasActive);

  @override
  String describe() => 'Delete layout "${previous.name}"';
}

/// Renames a block definition. Inserts are updated by separate entity patches.
final class RenameBlockPatch extends Patch {
  const RenameBlockPatch(this.from, this.to);

  final String from;
  final String to;

  @override
  DocumentChange applyTo(CadDocument document) {
    document.renameBlock(from, to);
    return const DocumentChange(structureChanged: true);
  }

  @override
  Patch inverse(CadDocument document) => RenameBlockPatch(to, from);

  @override
  String describe() => 'Rename block "$from" to "$to"';
}

/// A committed, invertible unit of work.
@immutable
class CommittedTransaction {
  const CommittedTransaction({
    required this.label,
    required this.source,
    required this.forward,
    required this.inverse,
    required this.change,
    required this.timestamp,
  });

  final String label;
  final ChangeSource source;

  /// Patches in application order, used for redo.
  final List<Patch> forward;

  /// Inverse patches in application order; undo walks them backwards.
  final List<Patch> inverse;

  final DocumentChange change;
  final DateTime timestamp;

  int get patchCount => forward.length;

  /// A short summary suitable for an undo menu or an AI turn receipt.
  String summarize() {
    if (forward.isEmpty) return label;
    final counts = <String, int>{};
    for (final patch in forward) {
      final key = patch.describe();
      counts[key] = (counts[key] ?? 0) + 1;
    }
    if (counts.length == 1) {
      final entry = counts.entries.first;
      return entry.value == 1 ? entry.key : '${entry.key} x${entry.value}';
    }
    return '$label (${forward.length} changes)';
  }

  @override
  String toString() => 'CommittedTransaction($label, $change)';
}

/// Accumulates document mutations, applying them eagerly.
///
/// Mutations take effect as they are recorded so that multi-step commands can
/// read back their own intermediate results. Each recorded patch also produces
/// its inverse, so [rollback] and undo work without snapshotting the drawing.
class Transaction {
  Transaction(
    this.document, {
    this.label = 'Edit',
    this.source = ChangeSource.user,
    this.enforceLayerLocks = true,
  });

  final CadDocument document;
  final String label;
  final ChangeSource source;

  /// When true, edits to entities on locked or frozen layers are refused and
  /// recorded in [skipped] instead of silently succeeding.
  final bool enforceLayerLocks;

  final List<Patch> _forward = [];
  final List<Patch> _inverse = [];

  /// Ids that were rejected because their layer is locked.
  final List<int> skipped = [];

  DocumentChange _change = const DocumentChange();
  bool _committed = false;
  bool _regenerating = false;

  /// Dimensions whose text grip was moved in this transaction. Regeneration
  /// follows the measured sources and would otherwise put the note back on the
  /// dimension line midpoint.
  final Set<int> _textEditedDimensions = {};

  bool get isEmpty => _forward.isEmpty;
  bool get isNotEmpty => _forward.isNotEmpty;
  bool get isCommitted => _committed;
  int get patchCount => _forward.length;
  DocumentChange get change => _change;

  void _run(Patch patch) {
    assert(!_committed, 'Transaction already committed');
    final inverse = patch.inverse(document);
    final change = patch.applyTo(document);
    _forward.add(patch);
    _inverse.add(inverse);
    _change = _change.merge(change);
  }

  bool _isEditable(int id) {
    if (!enforceLayerLocks) return true;
    final entity = document.entity(id);
    if (entity == null) return false;
    if (!document.isLayerEditable(entity.props.layer)) {
      skipped.add(id);
      return false;
    }
    return true;
  }

  /// Records an already-built patch.
  ///
  /// Used when a change set was produced elsewhere and then approved, such as
  /// an AI turn that was previewed before being applied.
  void applyRaw(Patch patch) => _run(patch);

  // -------------------------------------------------------------------------
  // Entities
  // -------------------------------------------------------------------------

  /// Adds [entity], returning the id it was stored under.
  int add(CadEntity entity, {String? blockName, int? index}) {
    final reuseId = entity.id > 0 && document.entity(entity.id) == null;
    final id = reuseId ? entity.id : document.allocateId();
    final stored = entity.id == id ? entity : entity.withId(id);
    _run(
      AddEntityPatch(
        entity: stored,
        blockName: blockName ?? document.currentBlockName,
        index: index,
      ),
    );
    return id;
  }

  /// Adds several entities, returning their ids in order.
  List<int> addAll(Iterable<CadEntity> entities, {String? blockName}) => [
    for (final entity in entities) add(entity, blockName: blockName),
  ];

  /// Erases an entity. Returns false when it is missing or locked.
  bool erase(int id) {
    if (!_isEditable(id)) return false;
    final entity = document.entity(id);
    final owner = document.ownerOf(id);
    if (entity == null || owner == null) return false;
    _run(
      RemoveEntityPatch(
        entity: entity,
        blockName: owner,
        index: document.entityIndexOf(id),
      ),
    );
    _detachOrphans({id});
    return true;
  }

  /// Erases several entities. Returns how many were actually removed.
  int eraseAll(Iterable<int> ids) {
    var count = 0;
    for (final id in ids.toList()) {
      if (erase(id)) count++;
    }
    return count;
  }

  /// Replaces an entity with [entity], matched by id.
  bool modify(CadEntity entity) {
    if (!_isEditable(entity.id)) return false;
    final before = document.entity(entity.id);
    if (before == null) return false;
    if (identical(before, entity)) return false;
    _run(ModifyEntityPatch(before: before, after: entity));
    if (entity is! DimensionEntity) {
      _regenAssociated({entity.id});
    }
    return true;
  }

  /// Applies a geometric transform to an entity.
  bool transform(int id, Mat3 matrix) {
    if (matrix.isIdentity) return false;
    if (!_isEditable(id)) return false;
    final before = document.entity(id);
    if (before == null) return false;
    _transformEntity(before, matrix);
    _regenAssociated({id});
    return true;
  }

  /// Applies a geometric transform to several entities.
  int transformAll(Iterable<int> ids, Mat3 matrix) {
    if (matrix.isIdentity) return 0;
    final list = ids.toList();
    var count = 0;
    final movedBlocks = <String>{};
    _regenerating = true;
    try {
      for (final id in list) {
        if (!_isEditable(id)) continue;
        final before = document.entity(id);
        if (before == null) continue;
        _transformEntity(before, matrix, movedBlocks: movedBlocks);
        count++;
      }
    } finally {
      _regenerating = false;
    }
    if (count > 0) _regenAssociated(list.toSet());
    return count;
  }

  void _transformEntity(
    CadEntity before,
    Mat3 matrix, {
    Set<String>? movedBlocks,
  }) {
    final after = before.transformed(matrix);
    if (before is DimensionEntity &&
        after is DimensionEntity &&
        before.blockName.isNotEmpty) {
      _run(
        ModifyEntityPatch(
          before: before,
          after: after.copyWith(
            blockName: before.blockName,
            measurement: _keptBlockMeasurement(before, after, matrix),
          ),
        ),
      );
      if (movedBlocks == null || movedBlocks.add(before.blockName)) {
        _transformAnonymousBlock(before.blockName, matrix);
      }
      return;
    }
    _run(ModifyEntityPatch(before: before, after: after));
  }

  /// Lengths in a kept `*D` stay on the stored measurement. Rereading the
  /// definition points would drop DIMLFAC and disagree with the painted note.
  static double _keptBlockMeasurement(
    DimensionEntity before,
    DimensionEntity after,
    Mat3 matrix,
  ) {
    final family = before.dimensionType & 0x0F;
    if (family == 2 || family == 5) return after.measurement;
    return before.measurement * matrix.meanScale;
  }

  /// A dimension's `*D` block is already in world coordinates. Rotating the
  /// definition points without these strokes would drop the cached graphics
  /// and rebuild an axis-snapped DIMLINEAR on top of neighbouring notes.
  void _transformAnonymousBlock(String name, Mat3 matrix) {
    final ids = document.entityIdsOf(name);
    if (ids == null || ids.isEmpty) return;
    for (final id in ids) {
      final entity = document.entity(id);
      if (entity == null) continue;
      _run(
        ModifyEntityPatch(before: entity, after: entity.transformed(matrix)),
      );
    }
  }

  void _regenAssociated(Set<int> movedIds) {
    if (_regenerating || movedIds.isEmpty) return;
    _regenerating = true;
    try {
      for (final entity in document.entities.toList()) {
        if (entity is! DimensionEntity || entity.sourceIds.isEmpty) continue;
        if (_textEditedDimensions.contains(entity.id)) continue;
        final sourcesMoved = entity.sourceIds.any(movedIds.contains);
        if (!sourcesMoved && !movedIds.contains(entity.id)) continue;
        // The dimension was transformed with its sources. Regenerating would
        // drop the *D block and snap DIMLINEAR back onto the axes.
        if (sourcesMoved && movedIds.contains(entity.id)) continue;
        if (!_isEditable(entity.id)) continue;
        final sources = <CadEntity>[
          for (final id in entity.sourceIds) ?document.entity(id),
        ];
        if (sources.isEmpty) continue;
        final next = DimensionOperations.regenDimension(
          entity,
          sources,
          sourcesMoved: sourcesMoved,
        );
        if (next == null || identical(next, entity)) continue;
        if (next.measurement == entity.measurement &&
            next.definitionPoints.length == entity.definitionPoints.length &&
            _samePoints(next.definitionPoints, entity.definitionPoints) &&
            next.textPosition == entity.textPosition) {
          continue;
        }
        _run(ModifyEntityPatch(before: entity, after: next));
      }
    } finally {
      _regenerating = false;
    }
  }

  /// Clears [sourceIds] when every measured object is gone so the dimension
  /// stays a frozen last measurement instead of a live association to a
  /// missing handle.
  void _detachOrphans(Set<int> removedIds) {
    if (removedIds.isEmpty) return;
    for (final entity in document.entities.toList()) {
      if (entity is! DimensionEntity || entity.sourceIds.isEmpty) continue;
      if (!entity.sourceIds.any(removedIds.contains)) continue;
      final remaining = [
        for (final id in entity.sourceIds)
          if (document.entity(id) != null) id,
      ];
      if (remaining.length == entity.sourceIds.length) continue;
      if (!_isEditable(entity.id)) continue;
      _run(
        ModifyEntityPatch(
          before: entity,
          after: entity.copyWith(sourceIds: remaining),
        ),
      );
    }
  }

  static bool _samePoints(List<Vec2> a, List<Vec2> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i].distanceTo(b[i]) > 1e-9) return false;
    }
    return true;
  }

  /// Copies entities through [matrix], returning the new ids.
  List<int> duplicate(Iterable<int> ids, Mat3 matrix) {
    final created = <int>[];
    final remap = <int, int>{};
    for (final id in ids.toList()) {
      final source = document.entity(id);
      if (source == null) continue;
      final owner = document.ownerOf(id) ?? document.currentBlockName;
      final copy = matrix.isIdentity
          ? source.withId(0)
          : source.transformed(matrix).withId(0);
      final newId = add(copy, blockName: owner);
      remap[id] = newId;
      created.add(newId);
    }
    for (final newId in created) {
      final entity = document.entity(newId);
      if (entity == null) continue;
      final remapped = entity.remappedIds(remap);
      if (identical(remapped, entity)) continue;
      _run(ModifyEntityPatch(before: entity, after: remapped));
    }
    return created;
  }

  /// Changes the common attributes of an entity.
  bool setProps(int id, EntityProps props) {
    if (!_isEditable(id)) return false;
    final before = document.entity(id);
    if (before == null || before.props == props) return false;
    _run(ModifyEntityPatch(before: before, after: before.withProps(props)));
    return true;
  }

  /// Moves entities to a different layer.
  int setLayerOf(Iterable<int> ids, String layer) {
    var count = 0;
    for (final id in ids.toList()) {
      final entity = document.entity(id);
      if (entity == null) continue;
      if (setProps(id, entity.props.copyWith(layer: layer))) count++;
    }
    return count;
  }

  /// Shows or hides entities without deleting them.
  int setVisibleOf(Iterable<int> ids, bool visible) {
    var count = 0;
    for (final id in ids.toList()) {
      final entity = document.entity(id);
      if (entity == null) continue;
      if (setProps(id, entity.props.copyWith(visible: visible))) count++;
    }
    return count;
  }

  /// Changes the linetype of entities.
  int setLineTypeOf(Iterable<int> ids, String lineType) {
    var count = 0;
    for (final id in ids.toList()) {
      final entity = document.entity(id);
      if (entity == null) continue;
      if (setProps(id, entity.props.copyWith(lineType: lineType))) count++;
    }
    return count;
  }

  /// Changes the lineweight of entities.
  int setLineWeightOf(Iterable<int> ids, int lineWeight) {
    var count = 0;
    for (final id in ids.toList()) {
      final entity = document.entity(id);
      if (entity == null) continue;
      if (setProps(id, entity.props.copyWith(lineWeight: lineWeight))) {
        count++;
      }
    }
    return count;
  }

  /// Changes the colour of entities.
  int setColorOf(Iterable<int> ids, CadColor color) {
    var count = 0;
    for (final id in ids.toList()) {
      final entity = document.entity(id);
      if (entity == null) continue;
      if (setProps(id, entity.props.copyWith(color: color))) count++;
    }
    return count;
  }

  /// Moves a grip of an entity to a new location.
  bool moveGrip(int id, int gripIndex, Vec2 target) {
    if (!_isEditable(id)) return false;
    final before = document.entity(id);
    if (before == null) return false;
    final textGrip =
        before is DimensionEntity &&
        gripIndex == before.definitionPoints.length;
    final after = before.withGrip(gripIndex, target);
    if (identical(after, before)) return false;
    _run(ModifyEntityPatch(before: before, after: after));
    if (textGrip) {
      _textEditedDimensions.add(id);
    } else {
      _regenAssociated({id});
    }
    return true;
  }

  // -------------------------------------------------------------------------
  // Tables
  // -------------------------------------------------------------------------

  void putLayer(LayerDef layer) => _run(PutLayerPatch(layer));

  /// Renames a layer and updates every entity that uses it.
  bool renameLayer(String from, String to) {
    if (from == to || to.isEmpty) return false;
    if (document.layer(from) == null) return false;
    final clash = document.layers.keys.any(
      (name) =>
          name.toLowerCase() == to.toLowerCase() &&
          name.toLowerCase() != from.toLowerCase(),
    );
    if (clash) return false;
    _run(RenameLayerPatch(from, to));
    return true;
  }

  /// Sets the layer new entities are created on.
  void setCurrentLayer(String name) {
    if (document.currentLayer == name) return;
    _run(CurrentLayerPatch(name, document.currentLayer));
  }

  /// Removes a layer. Refuses to remove layer `0` or a layer still in use.
  bool removeLayer(String name) {
    if (name == '0') return false;
    final existing = document.layer(name);
    if (existing == null) return false;
    // Removing the current layer would leave $CLAYER pointing at a missing
    // table record. Callers must switch current layer first.
    if (name == document.currentLayer) return false;
    final inUse = document.entities.any((entity) => entity.props.layer == name);
    if (inUse) return false;
    _run(RemoveLayerPatch(name, existing));
    return true;
  }

  void putLineType(LineTypeDef lineType) =>
      _run(PutLineTypePatch(lineType, document.lineTypes[lineType.name]));

  void putTextStyle(TextStyleDef style) =>
      _run(PutTextStylePatch(style, document.namedTextStyle(style.name)));

  /// Sets the style new TEXT / MTEXT are created with.
  void setCurrentTextStyle(String name) {
    if (document.currentTextStyle == name) return;
    _run(CurrentTextStylePatch(name, document.currentTextStyle));
  }

  void putDimStyle(DimStyleDef style) =>
      _run(PutDimStylePatch(style, document.namedDimStyle(style.name)));

  /// Sets the style new dimensions are created with.
  void setCurrentDimStyle(String name) {
    if (document.currentDimStyle == name) return;
    _run(CurrentDimStylePatch(name, document.currentDimStyle));
  }

  void putBlock(BlockRecord block) =>
      _run(PutBlockPatch(block, document.blocks[block.name]));

  bool renameBlock(String from, String to) {
    final existing = document.blocks[from];
    if (existing == null ||
        existing.isLayoutBlock ||
        existing.isAnonymous ||
        existing.isXref) {
      return false;
    }
    if (from == to || to.isEmpty) return false;
    final clash = document.blocks.keys.any(
      (name) =>
          name.toUpperCase() == to.toUpperCase() &&
          name.toUpperCase() != from.toUpperCase(),
    );
    if (clash) return false;
    _run(RenameBlockPatch(from, to));
    return true;
  }

  bool removeBlock(String name) {
    final existing = document.blocks[name];
    if (existing == null || existing.isLayoutBlock) return false;
    final entities = [
      for (final id in existing.entityIds) ?document.entity(id),
    ];
    _run(RemoveBlockPatch(name, existing, entities: entities));
    return true;
  }

  void setHeaderVariable(String key, String value) =>
      _run(HeaderVariablePatch(key, value, document.headerVariables[key]));

  void setActiveLayout(String name) =>
      _run(ActiveLayoutPatch(name, document.activeLayoutName));

  /// Creates or replaces a layout tab. Undo of a newly created tab
  /// removes it; undo of a replacement restores the previous sheet.
  void putLayout(Layout layout) => _run(PutLayoutPatch(layout));

  /// Drops a paper tab. Model space cannot be removed. Returns false when
  /// the name is missing or reserved.
  bool removeLayout(String name) {
    Layout? previous;
    for (final layout in document.layouts) {
      if (layout.name == name) {
        previous = layout;
        break;
      }
    }
    if (previous == null || previous.isModelSpace) return false;
    _run(
      RemoveLayoutPatch(
        previous,
        wasActive: document.activeLayoutName == previous.name,
      ),
    );
    return true;
  }

  // -------------------------------------------------------------------------
  // Lifecycle
  // -------------------------------------------------------------------------

  /// Finalizes the transaction. Returns null when nothing changed.
  CommittedTransaction? commit() {
    assert(!_committed, 'Transaction already committed');
    // applyRaw / AI patch lists skip the per-call hooks, so a last pass
    // catches associated dimensions that still need to follow their sources.
    final touched = {..._change.modified, ..._change.removed};
    _regenAssociated(touched);
    _detachOrphans({..._change.removed});
    _committed = true;
    if (_forward.isEmpty) return null;
    return CommittedTransaction(
      label: label,
      source: source,
      forward: List.unmodifiable(_forward),
      inverse: List.unmodifiable(_inverse),
      change: _change,
      timestamp: DateTime.now(),
    );
  }

  /// Reverts everything recorded so far.
  DocumentChange rollback() {
    var change = const DocumentChange();
    for (var i = _inverse.length - 1; i >= 0; i--) {
      change = change.merge(_inverse[i].applyTo(document));
    }
    _forward.clear();
    _inverse.clear();
    _change = const DocumentChange();
    _committed = true;
    return change;
  }
}

/// Undo and redo history for one document.
class UndoStack {
  UndoStack({this.limit = 256});

  /// Maximum number of retained transactions.
  final int limit;

  final List<CommittedTransaction> _undo = [];
  final List<CommittedTransaction> _redo = [];

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  String? get nextUndoLabel => _undo.isEmpty ? null : _undo.last.summarize();
  String? get nextRedoLabel => _redo.isEmpty ? null : _redo.last.summarize();

  List<CommittedTransaction> get undoEntries => List.unmodifiable(_undo);
  int get depth => _undo.length;

  /// Records a committed transaction. Importer changes are not undoable.
  void push(CommittedTransaction transaction) {
    if (transaction.source == ChangeSource.importer) return;
    _undo.add(transaction);
    _redo.clear();
    while (_undo.length > limit) {
      _undo.removeAt(0);
    }
  }

  /// Reverts the most recent transaction.
  DocumentChange? undo(CadDocument document) {
    if (_undo.isEmpty) return null;
    final entry = _undo.removeLast();
    var change = const DocumentChange();
    for (var i = entry.inverse.length - 1; i >= 0; i--) {
      change = change.merge(entry.inverse[i].applyTo(document));
    }
    _redo.add(entry);
    return change;
  }

  /// Re-applies the most recently undone transaction.
  DocumentChange? redo(CadDocument document) {
    if (_redo.isEmpty) return null;
    final entry = _redo.removeLast();
    var change = const DocumentChange();
    for (final patch in entry.forward) {
      change = change.merge(patch.applyTo(document));
    }
    _undo.add(entry);
    return change;
  }

  /// Merges the last [count] undo entries into one.
  ///
  /// One AI turn can run several commands. The user should undo the turn, not
  /// one tool call inside it, so the agent loop records each edit and then
  /// asks the stack to collapse them.
  void coalesceLast(int count, {String? label}) {
    if (count <= 1 || _undo.length < count) return;
    final entries = _undo.sublist(_undo.length - count);
    _undo.removeRange(_undo.length - count, _undo.length);
    var change = const DocumentChange();
    final forward = <Patch>[];
    final inverse = <Patch>[];
    for (final entry in entries) {
      forward.addAll(entry.forward);
      inverse.addAll(entry.inverse);
      change = change.merge(entry.change);
    }
    _undo.add(
      CommittedTransaction(
        label: label ?? entries.last.label,
        source: entries.last.source,
        forward: forward,
        inverse: inverse,
        change: change,
        timestamp: entries.first.timestamp,
      ),
    );
  }

  void clear() {
    _undo.clear();
    _redo.clear();
  }
}
