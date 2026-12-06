import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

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
  const ViewRegenCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    context.view.invalidate();
    return const CommandResult.ok(message: 'Display regenerated.');
  }
}
