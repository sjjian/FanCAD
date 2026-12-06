import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'helpers.dart';

const _category = 'Draw';

const _spec = CommandSpec(
  id: 'draw.polygon',
  title: 'Polygon',
  category: _category,
  description: 'Draws a regular polygon inscribed in a circle.',
  aliases: ['pol', 'polygon'],
  inputs: [
    InputDecl(
      kind: InputKind.integer,
      name: 'sides',
      description: 'Number of sides, at least 3',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'center',
      description: 'Centre of the polygon',
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'radius',
      from: 'center',
      description: 'Distance from the centre to each vertex',
    ),
  ],
);

class DrawPolygonCommand extends Command {
  const DrawPolygonCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final sides = run.value<int>('sides')!;
    final center = run.value<Vec2>('center')!;
    final radius = run.value<double>('radius')!;
    if (sides < 3) {
      return const CommandResult.failed('A polygon needs at least 3 sides.');
    }
    if (radius <= 0) {
      return const CommandResult.failed('The radius must be positive.');
    }
    return commitDraw(context, 'Polygon', [
      EditOperations.polygon(
        center: center,
        radius: radius,
        sides: sides,
        props: EntityProps(layer: context.document.currentLayer),
      ),
    ]);
  }
}
