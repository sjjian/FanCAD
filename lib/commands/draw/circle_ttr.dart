import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import '../preview.dart';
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
      interactive: true,
      required: false,
      description: 'Point that marks the side of the first object',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'pick2',
      interactive: true,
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
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final first = session.document.entity(run.value<int>('first')!);
    final second = session.document.entity(run.value<int>('second')!);
    if (first == null || second == null) {
      return const CommandResult.failed('A tangent object no longer exists.');
    }
    final pick1 =
        run.value<Vec2>('pick1') ??
        run.value<Vec2>('pick1') ??
        tangentPick(first);
    final pick2 =
        run.value<Vec2>('pick2') ??
        run.value<Vec2>('pick2') ??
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
      props: EntityProps(layer: session.document.currentLayer),
    );
    if (circle == null) {
      return const CommandResult.failed(
        'No circle of that radius is tangent to both objects on the '
        'picked sides.',
      );
    }
    return commitDraw(session, run, 'Circle', [circle]);
  }

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) {
    if (current.name != 'pick1' && current.name != 'pick2') return null;
    final radius = partial.value<double>('radius');
    if (radius == null || radius <= 0) return null;
    final firstId = partial.value<int>('first');
    final secondId = partial.value<int>('second');
    final first = firstId == null ? null : document.entity(firstId);
    final second = secondId == null ? null : document.entity(secondId);
    if (first == null || second == null) return null;
    return (cursor) {
      final pick1 = current.name == 'pick1'
          ? cursor
          : partial.value<Vec2>('pick1') ?? tangentPick(first);
      final pick2 = current.name == 'pick2' ? cursor : tangentPick(second);
      final circle = EditOperations.circleTangentRadius(
        first,
        second,
        radius,
        pick1,
        pick2,
      );
      return circle == null ? const [] : previewOutline(document, circle);
    };
  }
}

Vec2 tangentPick(CadEntity entity) => switch (entity) {
  LineEntity(:final midpoint) => midpoint,
  CircleEntity(:final center) => center,
  ArcEntity(:final midPoint) => midPoint,
  _ => entity.computeBounds().center,
};
