import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'helpers.dart';

const _category = 'Draw';

const _spec = CommandSpec(
  id: 'draw.circleTtr',
  title: 'Circle (Tan Tan Radius)',
  category: _category,
  description:
      'Draws a circle of a given radius tangent to two lines, circles '
      'or arcs. The pick on each object chooses the side (and, for a '
      'circle, external versus internal tangent).',
  aliases: ['ttr', 'circlettr'],
  inputs: [
    InputDecl(
      kind: InputKind.entity,
      name: 'first',
      description: 'First tangent object',
    ),
    InputDecl(
      kind: InputKind.entity,
      name: 'second',
      description: 'Second tangent object',
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'radius',
      description: 'Radius of the new circle',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'pick1',
      required: false,
      description: 'Point that marks the side of the first object',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'pick2',
      required: false,
      description: 'Point that marks the side of the second object',
    ),
  ],
);

class DrawCircleTtrCommand extends Command {
  const DrawCircleTtrCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final first = context.document.entity(run.value<int>('first')!);
    final second = context.document.entity(run.value<int>('second')!);
    if (first == null || second == null) {
      return const CommandResult.failed('A tangent object no longer exists.');
    }
    final pick1 =
        run.value<Vec2>('pick1') ??
        run.extra<Vec2>('pick1') ??
        tangentPick(first);
    final pick2 =
        run.value<Vec2>('pick2') ??
        run.extra<Vec2>('pick2') ??
        tangentPick(second);
    final radius = run.value<double>('radius')!;
    if (radius <= 0) {
      return const CommandResult.failed('The radius must be positive.');
    }
    final circle = EditOperations.circleTangentRadius(
      first,
      second,
      radius,
      pick1,
      pick2,
      props: EntityProps(layer: context.document.currentLayer),
    );
    if (circle == null) {
      return const CommandResult.failed(
        'No circle of that radius is tangent to both objects on the '
        'picked sides.',
      );
    }
    return commitDraw(context, 'Circle', [circle]);
  }
}

Vec2 tangentPick(CadEntity entity) => switch (entity) {
  LineEntity(:final midpoint) => midpoint,
  CircleEntity(:final center) => center,
  ArcEntity(:final midPoint) => midPoint,
  _ => entity.computeBounds().center,
};
