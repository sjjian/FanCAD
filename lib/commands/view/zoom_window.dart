import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _view = 'View';

const _spec = CommandSpec(
  id: 'view.zoomWindow',
  title: 'Zoom Window',
  category: _view,
  description: 'Zooms to a rectangle you specify.',
  aliases: ['zw', 'zoomwindow'],
  inputs: [
    InputDecl(
      kind: InputKind.point,
      name: 'corner1',
      description: 'First corner',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'corner2',
      description: 'Opposite corner',
    ),
  ],
);

class ViewZoomWindowCommand extends Command {
  const ViewZoomWindowCommand(CommandHost host) : super(host: host);

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final first = run.value<Vec2>('corner1')!;
    final second = run.value<Vec2>('corner2')!;
    shell.zoomTo(Bounds2.fromCorners(first, second));
    return const CommandResult.ok();
  }
}
