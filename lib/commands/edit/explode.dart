import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../command.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.explode',
  title: 'Explode',
  category: _category,
  description:
      'Breaks polylines into their segments, block references into copies '
      'of their contents, and dimensions into the lines, arrows and text '
      'they draw.',
  aliases: ['x', 'explode'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
  ],
);

class EditExplodeCommand extends Command {
  const EditExplodeCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return const CommandResult.cancelled();

    final committed = context.edit('Explode', (transaction) {
      for (final id in ids) {
        final entity = context.document.entity(id);
        if (entity == null) continue;
        final pieces = entity.explode(context.document);
        if (pieces.isEmpty) continue;
        transaction
          ..addAll(pieces)
          ..erase(id);
      }
    });
    if (committed == null) {
      return const CommandResult.failed(
        'None of the selected objects can be exploded.',
      );
    }
    context.selection.replace(committed.change.added);
    return CommandResult(
      status: CommandStatus.ok,
      message:
          'Explode: ${committed.change.removed.length} object(s) became '
          '${committed.change.added.length}.',
      data: {'ids': committed.change.added},
      transaction: committed,
    );
  }
}
