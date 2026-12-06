import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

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
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final hidden = [
      for (final entity in session.document.activeEntities)
        if (!entity.props.visible) entity.id,
    ];
    if (hidden.isEmpty) {
      return const CommandResult.ok(message: 'Nothing is hidden.');
    }
    final committed = editCommand(session, run, 'Unisolate Objects', (
      transaction,
    ) {
      transaction.setVisibleOf(hidden, true);
    });
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Restored ${hidden.length} hidden object(s).',
      transaction: committed,
    );
  }
}
