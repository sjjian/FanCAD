import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import '../preview.dart';

import '../command.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.offset',
  title: 'Offset',
  category: _category,
  description:
      'Creates parallel copies of lines, arcs, circles, polylines and regions '
      'at a fixed distance.',
  aliases: ['o', 'offset'],
  inputs: [
    InputDecl(
      kind: InputKind.distance,
      name: 'distance',
      description: 'Offset distance',
    ),
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'side',
      description: 'A point on the side to offset towards',
    ),
  ],
);

class EditOffsetCommand extends Command {
  const EditOffsetCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  String? get icon => 'offset';

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final distance = run.value<double>('distance') ?? 0;
    if (distance <= 0) {
      return const CommandResult.failed('The distance must be positive.');
    }
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return const CommandResult.cancelled();
    final side = run.value<Vec2>('side')!;

    final created = <CadEntity>[];
    final skipped = <String>[];
    for (final id in ids) {
      final entity = session.document.entity(id);
      if (entity == null) continue;
      final offset = EditOperations.offset(entity, distance, side);
      if (offset == null) {
        skipped.add(entity.kind.name);
        continue;
      }
      created.add(offset);
    }
    if (created.isEmpty) {
      return CommandResult.failed(
        'Offset is not supported for ${skipped.toSet().join(', ')}.',
      );
    }
    final committed = editCommand(session, run, 'Offset', (transaction) {
      transaction.addAll(created);
    });
    if (committed == null) {
      return const CommandResult.failed('Nothing was offset.');
    }
    session.selection.replace(committed.change.added);
    return CommandResult(
      status: CommandStatus.ok,
      message: skipped.isEmpty
          ? 'Offset ${committed.change.added.length} object(s).'
          : 'Offset ${committed.change.added.length} object(s); '
                '${skipped.length} unsupported type(s) were skipped.',
      data: {'ids': committed.change.added},
      transaction: committed,
    );
  }

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) {
    if (current.name != 'side') return null;
    final distance = partial.value<double>('distance') ?? 0;
    final ids = partial.value<List<int>>('ids') ?? const <int>[];
    if (distance <= 0 || ids.isEmpty) return null;
    return (cursor) {
      final shapes = <OverlayShape>[];
      for (final entity in previewEntities(document, ids)) {
        final offset = EditOperations.offset(entity, distance, cursor);
        if (offset != null) shapes.addAll(previewOutline(document, offset));
      }
      return shapes.isEmpty ? [OverlayPoint(cursor)] : shapes;
    };
  }
}
