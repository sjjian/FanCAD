import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../command.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.erase',
  title: 'Erase',
  category: _category,
  description: 'Deletes the selected objects.',
  aliases: ['e', 'erase', 'delete'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
  ],
);

class EditEraseCommand extends Command {
  const EditEraseCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  String? get icon => 'erase';

  @override
  CommandRisk get risk => CommandRisk.destructive;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return const CommandResult.cancelled();
    final committed = context.edit('Erase', (transaction) {
      transaction.eraseAll(ids);
    });
    if (committed == null) {
      return const CommandResult.failed(
        'Nothing was erased; the objects may be on a locked layer.',
      );
    }
    context.selection.clear();
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Erased ${committed.change.removed.length} object(s).',
      data: {'erased': committed.change.removed},
      transaction: committed,
    );
  }
}
