import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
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
  const ViewZoomWindowCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final first = run.value<Vec2>('corner1')!;
    final second = run.value<Vec2>('corner2')!;
    context.view.zoomTo(Bounds2.fromCorners(first, second));
    return const CommandResult.ok();
  }
}
