import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.join',
  title: 'Join',
  category: _category,
  description:
      'Joins selected lines, arcs and open polylines whose endpoints meet '
      'into a single polyline. A piece is reversed when that is how it '
      'touches the chain; a loop whose ends meet is stored closed.',
  aliases: ['j', 'join'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
  ],
);

class EditJoinCommand extends Command {
  const EditJoinCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    final pieces = <CadEntity>[
      for (final id in ids)
        if (context.document.entity(id) case final CadEntity entity)
          if (entity is LineEntity ||
              entity is ArcEntity ||
              (entity is PolylineEntity && !entity.closed))
            entity,
    ];
    if (pieces.length < 2) {
      return const CommandResult.failed(
        'Select at least two lines, arcs or open polylines to join.',
      );
    }

    final joined = EditOperations.joinEntities(pieces);
    if (joined == null) {
      return const CommandResult.failed(
        'The selected objects do not form a single connected chain.',
      );
    }
    final committed = context.edit('Join', (transaction) {
      transaction
        ..add(joined)
        ..eraseAll([for (final piece in pieces) piece.id]);
    });
    if (committed == null) {
      return const CommandResult.failed('Nothing was joined.');
    }
    context.selection.replace(committed.change.added);
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Joined ${pieces.length} objects into one polyline.',
      transaction: committed,
    );
  }
}
