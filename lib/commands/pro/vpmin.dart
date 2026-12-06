import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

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
  const LayoutVpminCommand(CommandHost host) : super(host: host);

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final name = shell.maximizedLayout(session);
    if (name == null) {
      return const CommandResult.failed('No viewport is maximized.');
    }
    if (!session.document.setActiveLayout(name)) {
      shell.setMaximizedViewport(session);
      return CommandResult.failed('Layout "$name" is gone.');
    }
    shell.setMaximizedViewport(session);
    shell.invalidate();
    shell.zoomTo(null);
    return CommandResult.ok(
      message: 'Returned to $name.',
      data: {'layout': name},
    );
  }
}
