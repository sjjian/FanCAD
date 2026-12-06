import 'dart:math' as math;

import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _category = 'Inquiry';

const _spec = CommandSpec(
  id: 'query.angle',
  title: 'Angle',
  category: _category,
  description:
      'Measures the angle at a vertex between two rays. The first point is '
      'the vertex; the next two define the sides.',
  aliases: ['ang', 'angle'],
  inputs: [
    InputDecl(
      kind: InputKind.point,
      name: 'vertex',
      description: 'Vertex of the angle',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'first',
      description: 'A point on the first ray',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'second',
      description: 'A point on the second ray',
    ),
  ],
);

class QueryAngleCommand extends Command {
  const QueryAngleCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  CommandRisk get risk => CommandRisk.readOnly;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final vertex = run.value<Vec2>('vertex')!;
    final first = run.value<Vec2>('first')!;
    final second = run.value<Vec2>('second')!;

    final firstDir = first - vertex;
    final secondDir = second - vertex;
    if (firstDir.lengthSquared < 1e-20 || secondDir.lengthSquared < 1e-20) {
      return const CommandResult.failed(
        'Each ray needs a point distinct from the vertex.',
      );
    }
    var sweep = secondDir.angle - firstDir.angle;
    while (sweep <= -math.pi) {
      sweep += math.pi * 2;
    }
    while (sweep > math.pi) {
      sweep -= math.pi * 2;
    }
    final signed = sweep * 180 / math.pi;
    final interior = sweep.abs() * 180 / math.pi;
    final line =
        '  Angle = ${interior.toStringAsFixed(4)}°  '
        '(signed ${signed.toStringAsFixed(4)}°)';
    return CommandResult(
      status: CommandStatus.ok,
      message:
          'Angle = ${interior.toStringAsFixed(4)}°, '
          'signed = ${signed.toStringAsFixed(2)}°',
      data: {'angle': interior, 'signed': signed},
      notes: [line],
    );
  }

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) {
    if (current.name != 'second') return null;
    final vertex = partial.value<Vec2>('vertex');
    final first = partial.value<Vec2>('first');
    if (vertex == null || first == null) return null;
    return (cursor) => [
      OverlayLine(vertex, first, dashed: false),
      OverlayLine(vertex, cursor, dashed: false),
      OverlayPoint(vertex),
      OverlayPoint(first),
      OverlayPoint(cursor),
    ];
  }
}
