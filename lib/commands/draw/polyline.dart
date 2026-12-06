import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'helpers.dart';

const _category = 'Draw';

const _spec = CommandSpec(
  id: 'draw.polyline',
  title: 'Polyline',
  category: _category,
  description:
      'Draws a connected sequence of segments as one polyline entity. Pass a '
      'points array to create it non-interactively.',
  aliases: ['pl', 'pline', 'polyline'],
  inputs: [
    InputDecl(
      kind: InputKind.points,
      name: 'points',
      required: false,
      handOff: true,
      description: 'Array of [x, y] vertices',
    ),
    InputDecl(
      kind: InputKind.confirm,
      name: 'closed',
      required: false,
      defaultValue: false,
      description: 'Whether to close the polyline back to its first vertex',
    ),
  ],
);

class DrawPolylineCommand extends Command {
  const DrawPolylineCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  String? get icon => 'polyline';

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final points = run.value<List<Vec2>>('points') ?? const <Vec2>[];
    if (points.length < 2) {
      return const CommandResult.failed(
        'Polyline needs points as [[x, y], [x, y], ...] with at least two '
        'vertices.',
      );
    }
    return commitDraw(context, 'Polyline', [
      PolylineEntity.fromPoints(
        id: 0,
        props: EntityProps(layer: context.document.currentLayer),
        points: points,
        closed: run.value<bool>('closed') ?? false,
      ),
    ]);
  }
}
