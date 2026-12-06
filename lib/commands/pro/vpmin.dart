import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../command.dart';

const _category = 'Output';

const _spec = CommandSpec(
  id: 'layout.vpmin',
  title: 'Minimize Viewport',
  category: _category,
  description:
      'Returns to the paper layout left by VPMAX and frames the sheet.',
  aliases: ['vpmin'],
  inputs: [],
);

class LayoutVpminCommand extends Command {
  const LayoutVpminCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final name = context.drawing.maximizedLayout(context.session);
    if (name == null) {
      return const CommandResult.failed('No viewport is maximized.');
    }
    if (!context.document.setActiveLayout(name)) {
      context.drawing.setMaximizedViewport(context.session);
      return CommandResult.failed('Layout "$name" is gone.');
    }
    context.drawing.setMaximizedViewport(context.session);
    context.view.invalidate();
    context.view.zoomTo(null);
    return CommandResult.ok(
      message: 'Returned to $name.',
      data: {'layout': name},
    );
  }
}
