import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import '../command_base.dart';

const _view = 'View';

const _inSpec = CommandSpec(
  id: 'view.zoomIn',
  title: 'Zoom In',
  category: _view,
  description: 'Magnifies the view about its centre.',
  inputs: [],
);

const _outSpec = CommandSpec(
  id: 'view.zoomOut',
  title: 'Zoom Out',
  category: _view,
  description: 'Shrinks the view about its centre.',
  inputs: [],
);

class ViewZoomInCommand extends Command implements CommandKeybindings {
  const ViewZoomInCommand(CommandHost host) : super(host: host);

  @override
  CommandSpec get spec => _inSpec;

  @override
  String? get icon => 'zoom-in';

  @override
  List<String> get keybindings => const ['ctrl+=', 'ctrl+numpadadd'];

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    shell.zoomBy(2);
    return const CommandResult.ok();
  }
}

class ViewZoomOutCommand extends Command implements CommandKeybindings {
  const ViewZoomOutCommand(CommandHost host) : super(host: host);

  @override
  CommandSpec get spec => _outSpec;

  @override
  String? get icon => 'zoom-out';

  @override
  List<String> get keybindings => const ['ctrl+-', 'ctrl+numpadsubtract'];

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    shell.zoomBy(0.5);
    return const CommandResult.ok();
  }
}
