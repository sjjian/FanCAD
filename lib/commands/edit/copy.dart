import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import '../preview.dart';

import '../command.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.copy',
  title: 'Copy',
  category: _category,
  description:
      'Copies the selected objects to one or more locations. Each second '
      'point is another copy from the same base; Escape finishes.',
  aliases: ['co', 'cp', 'copy'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
    InputDecl(kind: InputKind.point, name: 'from', description: 'Base point'),
    InputDecl(
      kind: InputKind.point,
      name: 'to',
      description: 'First destination of the base point',
    ),
    InputDecl(
      kind: InputKind.points,
      name: 'destinations',
      interactive: true,
      allowsEmpty: true,
      required: false,
      description: 'Additional [x, y] destinations, one copy each',
    ),
  ],
);

class EditCopyCommand extends Command {
  const EditCopyCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  String? get icon => 'copy';

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return const CommandResult.cancelled();
    final from = run.value<Vec2>('from')!;
    final destinations = <Vec2>[
      run.value<Vec2>('to')!,
      ...?run.value<List<Vec2>>('destinations'),
    ];

    final matrices = [
      for (final dest in destinations)
        Mat3.translation(dest.x - from.x, dest.y - from.y),
    ].where((matrix) => !matrix.isIdentity).toList();
    if (matrices.isEmpty) {
      return const CommandResult.cancelled('The transform is a no-op.');
    }

    final committed = editCommand(session, run, 'Copy', (transaction) {
      for (final matrix in matrices) {
        transaction.duplicate(ids, matrix);
      }
    });
    if (committed == null) {
      return const CommandResult.failed(
        'Copy affected nothing; the objects may be on a locked layer.',
      );
    }
    session.selection.replace(committed.change.added);
    return CommandResult(
      status: CommandStatus.ok,
      message: matrices.length == 1
          ? 'Copy: ${ids.length} object(s).'
          : 'Copy: ${ids.length} object(s) to ${matrices.length} locations.',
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
    if (current.name != 'to') return null;
    final from = partial.value<Vec2>('from');
    final ids = partial.value<List<int>>('ids') ?? const <int>[];
    if (from == null || ids.isEmpty) return null;
    final ghosts = previewOutlines(document, ids);
    if (ghosts.isEmpty) return null;
    return (cursor) {
      final delta = cursor - from;
      return [
        for (final shape in ghosts) shape.translated(delta),
        OverlayLine(from, cursor),
      ];
    };
  }
}
