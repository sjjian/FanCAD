import 'dart:async';

import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

import '../../services/assistant_images.dart';
import '../../services/clipboard.dart';

Future<CommandResult> captureClipboard(
  DocumentSession session,
  CommandParams run,
  ClipboardStore store, {
  required List<int> ids,
  required String verb,
  required bool cut,
  Vec2? base,
}) async {
  if (ids.isEmpty) return const CommandResult.cancelled();
  base ??= ClipPayload.lowerLeftOf(session.document, ids);
  final clip = ClipPayload.extract(session.document, ids, basePoint: base);
  if (clip == null) return const CommandResult.cancelled();
  store.clip = clip;
  // The picture clear talks to the system pasteboard. Awaiting it keeps
  // COPYCLIP as the running command, and the next Ctrl+C then cancels that
  // command, which clears the selection and opens a pick prompt.
  unawaited(clearClipboardPicture());

  if (!cut) {
    return CommandResult.ok(
      message: '$verb: ${clip.entities.length} object(s) copied.',
      data: {'count': clip.entities.length},
    );
  }

  final committed = editCommand(session, run, 'Cut', (transaction) {
    transaction.eraseAll(ids);
  });
  final erased = committed?.change.removed.length ?? 0;
  if (committed == null) {
    return CommandResult.ok(
      message:
          '$verb: ${clip.entities.length} object(s) copied; '
          'nothing was deleted (the objects may be on a locked layer).',
      data: {'count': clip.entities.length, 'erased': 0},
    );
  }
  session.selection.clear();
  return CommandResult(
    status: CommandStatus.ok,
    message:
        '$verb: ${clip.entities.length} object(s) cut'
        '${erased == clip.entities.length ? '.' : ' ($erased deleted).'}',
    data: {'count': clip.entities.length, 'erased': erased},
    transaction: committed,
  );
}

Future<CommandResult> pasteClipboard(
  DocumentSession session,
  CommandParams run,
  ClipboardStore store, {
  required bool asBlock,
  required bool original,
  Vec2? to,
}) async {
  final clip = store.clip;
  if (clip == null || clip.isEmpty) {
    return const CommandResult.cancelled('The clipboard is empty.');
  }

  final Vec2 insertion;
  if (original) {
    insertion = clip.basePoint;
  } else {
    if (to == null) {
      return const CommandResult.cancelled('No insertion point was chosen.');
    }
    insertion = to;
  }

  final label = asBlock
      ? 'Paste as Block'
      : original
      ? 'Paste to Original Coordinates'
      : 'Paste';
  final committed = editCommand(session, run, label, (transaction) {
    clip.paste(transaction, insertion: insertion, asBlock: asBlock);
  });
  if (committed == null) {
    return const CommandResult.failed('Nothing was pasted.');
  }
  final added = committed.change.added;
  // Block contents are also "added"; selection should be the objects that
  // landed in the current space, not the internals of imported blocks.
  final space = session.document.currentBlockName;
  final visible = [
    for (final id in added)
      if (session.document.ownerOf(id) == space) id,
  ];
  session.selection.replace(visible.isEmpty ? added : visible);
  return CommandResult(
    status: CommandStatus.ok,
    message: asBlock
        ? 'Paste as block: 1 insert.'
        : 'Paste: ${visible.length} object(s).',
    data: {'ids': visible.isEmpty ? added : visible},
    transaction: committed,
  );
}

/// The clipboard following the insertion point, for PASTECLIP and PASTEBLOCK.
///
/// The command already owns the store, so the preview reads it directly
/// instead of going through the workspace.
PreviewBuilder? clipboardPastePreview(ClipboardStore store) {
  final clip = store.clip;
  if (clip == null || clip.isEmpty) return null;
  final shapes = pastePreviewShapes(clip);
  final base = clip.basePoint;
  return (cursor) => [
    for (final shape in shapes) shape.translated(cursor - base),
  ];
}

/// Clip geometry in source coordinates, including INSERT contents from the
/// clip rather than the destination drawing.
List<OverlayShape> pastePreviewShapes(
  ClipPayload clip, {
  StyleResolver styles = StyleResolver.passthrough,
}) {
  final emit = EmitContext(
    tolerance: 0.05,
    blocks: _ClipBlocks(clip),
    styles: styles,
  );
  final shapes = <OverlayShape>[];
  for (final entity in clip.entities) {
    shapes.addAll(_outline(emit, entity));
  }
  return shapes;
}

List<OverlayShape> _outline(EmitContext emit, CadEntity entity) {
  final sink = PolylineSink();
  entity.emit(emit, sink);
  return overlayOutlinesOf(sink);
}

/// Block table carried on the clip, so a paste into an empty drawing can
/// still flatten INSERTs that do not exist in the target yet.
class _ClipBlocks implements BlockLookup {
  _ClipBlocks(this.clip);

  final ClipPayload clip;
  final Map<String, Bounds2> _bounds = {};

  BlockRecord? _block(String name) {
    final direct = clip.blocks[name];
    if (direct != null) return direct;
    final needle = name.toUpperCase();
    for (final block in clip.blocks.values) {
      if (block.name.toUpperCase() == needle) return block;
    }
    return null;
  }

  @override
  List<int>? entityIdsOf(String blockName) => _block(blockName)?.entityIds;

  @override
  bool blockHasText(String blockName) {
    final ids = entityIdsOf(blockName);
    if (ids == null) return false;
    return ids.any((id) {
      final member = clip.blockEntities[id];
      return member is TextLike && member.content.trim().isNotEmpty;
    });
  }

  @override
  void emitBlock(String blockName, EmitContext context, GeometrySink sink) {
    final block = _block(blockName);
    if (block == null) return;
    final needsOffset = block.basePoint != const Vec2.zero();
    final effective = needsOffset
        ? context.descend(
            Mat3.translation(-block.basePoint.x, -block.basePoint.y),
            context.inheritedStyle,
          )
        : context;
    for (final id in block.entityIds) {
      final entity = clip.blockEntities[id];
      if (entity == null || !entity.props.visible) continue;
      entity.emit(effective, sink);
    }
  }

  @override
  Bounds2 boundsOf(String blockName) {
    final cached = _bounds[blockName];
    if (cached != null) return cached;
    final block = _block(blockName);
    if (block == null) return const Bounds2.empty();
    _bounds[blockName] = const Bounds2.empty();
    var box = const Bounds2.empty();
    for (final id in block.entityIds) {
      final entity = clip.blockEntities[id];
      if (entity == null || !entity.props.visible) continue;
      box = box.union(entity.computeBounds(blocks: this));
    }
    return _bounds[blockName] = box;
  }
}
