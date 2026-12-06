import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _view = 'View';

const _spec = CommandSpec(
  id: 'view.regen',
  title: 'Regenerate',
  category: _view,
  description:
      'Rebuilds the display list, discarding cached curve tessellations.',
  aliases: ['re', 'regen'],
  inputs: [],
);

class ViewRegenCommand extends Command {
  const ViewRegenCommand(CommandHost host) : super(host: host);

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    shell.invalidate();
    return const CommandResult.ok(message: 'Display regenerated.');
  }
}
