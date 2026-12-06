import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import '../command_base.dart';

const _view = 'View';

const _spec = CommandSpec(
  id: 'view.zoomExtents',
  title: 'Zoom Extents',
  category: _view,
  description: 'Fits the whole drawing in the window.',
  aliases: ['ze', 'zoomextents'],
  inputs: [],
);

class ViewZoomExtentsCommand extends Command implements CommandKeybindings {
  const ViewZoomExtentsCommand(CommandHost host) : super(host: host);

  @override
  CommandSpec get spec => _spec;

  @override
  String? get icon => 'zoom-extents';
  @override
  List<String> get keybindings => const ['ctrl+shift+e', 'home'];

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    if (session.document.isEmpty) {
      return const CommandResult.failed('The drawing is empty.');
    }
    shell.zoomTo(null);
    return const CommandResult.ok();
  }
}
