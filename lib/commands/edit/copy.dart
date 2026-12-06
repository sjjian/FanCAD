import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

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
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return const CommandResult.cancelled();
    final from = run.value<Vec2>('from')!;
    final destinations = <Vec2>[
      run.value<Vec2>('to')!,
      ...?run.extra<List<Vec2>>('moreDestinations'),
      ...?run.value<List<Vec2>>('destinations'),
    ];

    final matrices = [
      for (final dest in destinations)
        Mat3.translation(dest.x - from.x, dest.y - from.y),
    ].where((matrix) => !matrix.isIdentity).toList();
    if (matrices.isEmpty) {
      return const CommandResult.cancelled('The transform is a no-op.');
    }

    final committed = context.edit('Copy', (transaction) {
      for (final matrix in matrices) {
        transaction.duplicate(ids, matrix);
      }
    });
    if (committed == null) {
      return const CommandResult.failed(
        'Copy affected nothing; the objects may be on a locked layer.',
      );
    }
    context.selection.replace(committed.change.added);
    return CommandResult(
      status: CommandStatus.ok,
      message: matrices.length == 1
          ? 'Copy: ${ids.length} object(s).'
          : 'Copy: ${ids.length} object(s) to ${matrices.length} locations.',
      data: {'ids': committed.change.added},
      transaction: committed,
    );
  }
}
