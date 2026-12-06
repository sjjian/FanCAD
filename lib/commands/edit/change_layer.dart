import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../command.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.changeLayer',
  title: 'Change Layer',
  category: _category,
  description: 'Moves the selected objects onto a different layer.',
  aliases: ['chlayer'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'layer',
      description: 'Target layer name',
    ),
  ],
);

class EditChangeLayerCommand extends Command {
  const EditChangeLayerCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return const CommandResult.cancelled();
    final layer = run.value<String>('layer') ?? '';
    if (context.document.layer(layer) == null) {
      return CommandResult.failed('There is no layer named "$layer".');
    }
    final committed = context.edit('Change Layer', (transaction) {
      transaction.setLayerOf(ids, layer);
    });
    if (committed == null) {
      return const CommandResult.failed('Nothing changed.');
    }
    return CommandResult(
      status: CommandStatus.ok,
      message:
          'Moved ${committed.change.modified.length} object(s) to '
          '"$layer".',
      transaction: committed,
    );
  }
}
