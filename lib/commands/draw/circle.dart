import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'helpers.dart';

const _category = 'Draw';

const _spec = CommandSpec(
  id: 'draw.circle',
  title: 'Circle',
  category: _category,
  description: 'Draws a circle from a centre point and a radius.',
  aliases: ['c', 'circle'],
  inputs: [
    InputDecl(
      kind: InputKind.point,
      name: 'center',
      description: 'Centre of the circle',
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'radius',
      from: 'center',
      description: 'Radius in drawing units',
    ),
  ],
);

class DrawCircleCommand extends Command {
  const DrawCircleCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  String? get icon => 'circle';

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final center = run.value<Vec2>('center')!;
    final radius = run.value<double>('radius')!;
    if (radius <= 0) {
      return const CommandResult.failed('The radius must be positive.');
    }
    return commitDraw(context, 'Circle', [
      CircleEntity(
        id: 0,
        props: EntityProps(layer: context.document.currentLayer),
        center: center,
        radius: radius,
      ),
    ]);
  }
}
