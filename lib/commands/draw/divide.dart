import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'helpers.dart';

const _category = 'Draw';

const _spec = CommandSpec(
  id: 'draw.divide',
  title: 'Divide',
  category: _category,
  description:
      'Places point markers that split a line, polyline, arc or circle '
      'into equal segments. Open objects leave the endpoints unmarked; '
      'a circle or closed polyline places a marker at every interval. '
      'A bulge is followed as its arc, not the chord.',
  aliases: ['div', 'divide'],
  inputs: [
    InputDecl(
      kind: InputKind.entity,
      name: 'target',
      required: false,
      description: 'The object to divide',
    ),
    InputDecl(
      kind: InputKind.integer,
      name: 'segments',
      description: 'Number of equal segments, at least 2',
    ),
  ],
);

class DrawDivideCommand extends Command {
  const DrawDivideCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final targetId = run.value<int>('target');
    if (targetId == null) {
      return const CommandResult.cancelled();
    }
    final target = context.document.entity(targetId);
    if (target is! LineEntity &&
        target is! PolylineEntity &&
        target is! ArcEntity &&
        target is! CircleEntity) {
      return const CommandResult.failed(
        'Divide supports lines, polylines, arcs and circles.',
      );
    }
    final segments = run.value<int>('segments')!;
    if (segments < 2) {
      return const CommandResult.failed(
        'A division needs at least two segments.',
      );
    }
    final points =
        run.extra<List<Vec2>>('points') ??
        EditOperations.divide(target as Curve, segments);
    if (points.isEmpty) {
      return const CommandResult.failed('Nothing to place.');
    }
    final props = EntityProps(layer: context.document.currentLayer);
    return commitDraw(context, 'Divide', [
      for (final at in points) PointEntity(id: 0, props: props, position: at),
    ]);
  }
}
