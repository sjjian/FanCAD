import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'helpers.dart';

const _category = 'Draw';

const _spec = CommandSpec(
  id: 'draw.ellipse',
  title: 'Ellipse',
  category: _category,
  description:
      'Draws an ellipse from a centre, one axis endpoint, and the distance '
      'to the other axis.',
  aliases: ['el', 'ellipse'],
  inputs: [
    InputDecl(
      kind: InputKind.point,
      name: 'center',
      description: 'Centre of the ellipse',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'axisEnd',
      from: 'center',
      description: 'End of the first axis',
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'otherRadius',
      from: 'center',
      description: 'Distance from the centre to the other axis',
    ),
  ],
);

class DrawEllipseCommand extends Command {
  const DrawEllipseCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final center = run.value<Vec2>('center')!;
    final axisEnd = run.value<Vec2>('axisEnd')!;
    final otherRadius = run.value<double>('otherRadius')!;
    final ellipse = EditOperations.ellipse(
      center: center,
      axisEnd: axisEnd,
      otherRadius: otherRadius,
      props: EntityProps(layer: context.document.currentLayer),
    );
    if (ellipse == null) {
      return const CommandResult.failed(
        'The ellipse needs a positive axis length.',
      );
    }
    return commitDraw(context, 'Ellipse', [ellipse]);
  }
}
