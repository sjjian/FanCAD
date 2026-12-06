import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../command.dart';
import '../command_base.dart';

const _select = 'Select';

const _spec = CommandSpec(
  id: 'view.unisolateObjects',
  title: 'Unisolate Objects',
  category: _select,
  description:
      'Shows every object that Isolate or Hide had turned off in the '
      'current space.',
  aliases: ['unisolate', 'unisolateobjects'],
  inputs: [],
);

class ViewUnisolateObjectsCommand extends Command
    implements CommandKeybindings {
  const ViewUnisolateObjectsCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  List<String> get keybindings => const ['ctrl+shift+u'];

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final hidden = [
      for (final entity in context.document.activeEntities)
        if (!entity.props.visible) entity.id,
    ];
    if (hidden.isEmpty) {
      return const CommandResult.ok(message: 'Nothing is hidden.');
    }
    final committed = context.edit('Unisolate Objects', (transaction) {
      transaction.setVisibleOf(hidden, true);
    });
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Restored ${hidden.length} hidden object(s).',
      transaction: committed,
    );
  }
}
