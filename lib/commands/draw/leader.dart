import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'helpers.dart';

const _category = 'Draw';

const _spec = CommandSpec(
  id: 'draw.leader',
  title: 'Leader',
  category: _category,
  description:
      'Draws a leader from an arrow tip through one or more vertices. '
      'Optional annotation text sits on a horizontal landing at the last '
      'point, the same way AutoCAD LEADER places a callout.',
  aliases: ['le', 'leader', 'qleader'],
  inputs: [
    InputDecl(
      kind: InputKind.points,
      name: 'points',
      required: false,
      handOff: true,
      description: 'Array of [x, y] vertices, first is the arrow tip',
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'text',
      required: false,
      description: 'Annotation placed at the landing; empty is the leader only',
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'height',
      required: false,
      defaultValue: 2.5,
      description: 'Annotation height in drawing units',
    ),
    InputDecl(
      kind: InputKind.confirm,
      name: 'arrow',
      required: false,
      defaultValue: true,
      description: 'Whether the first vertex draws an arrowhead',
    ),
  ],
);

class DrawLeaderCommand extends Command {
  const DrawLeaderCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  String? get icon => 'leader';

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final points = run.value<List<Vec2>>('points') ?? const <Vec2>[];
    if (points.length < 2) {
      return const CommandResult.failed('A leader needs at least two points.');
    }
    final created = DimensionOperations.leader(
      points,
      props: EntityProps(layer: context.document.currentLayer),
      annotation: run.value<String>('text') ?? '',
      textHeight: run.value<double>('height') ?? 2.5,
      hasArrowHead: run.value<bool>('arrow') ?? true,
    );
    if (created == null) {
      return const CommandResult.failed(
        'A leader needs at least two distinct points.',
      );
    }
    return commitDraw(context, 'Leader', created);
  }
}
