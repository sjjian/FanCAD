import 'dart:math' as math;

import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _category = 'Inquiry';

const _spec = CommandSpec(
  id: 'query.distance',
  title: 'Distance',
  category: _category,
  description: 'Measures the distance and angle between two points.',
  aliases: ['di', 'dist'],
  inputs: [
    InputDecl(kind: InputKind.point, name: 'from'),
    InputDecl(kind: InputKind.point, name: 'to'),
  ],
);

class QueryDistanceCommand extends Command {
  const QueryDistanceCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  CommandRisk get risk => CommandRisk.readOnly;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final from = run.value<Vec2>('from')!;
    final to = run.value<Vec2>('to')!;
    final delta = to - from;
    final degrees = delta.angle * 180 / math.pi;
    return CommandResult(
      status: CommandStatus.ok,
      message:
          'Distance = ${delta.length.toStringAsFixed(4)}, '
          'angle = ${degrees.toStringAsFixed(2)}°, '
          'dX = ${delta.x.toStringAsFixed(4)}, '
          'dY = ${delta.y.toStringAsFixed(4)}',
      data: {
        'distance': delta.length,
        'angle': degrees,
        'dx': delta.x,
        'dy': delta.y,
      },
    );
  }

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) {
    if (current.name != 'to') return null;
    final from = partial.value<Vec2>('from');
    if (from == null) return null;
    return (cursor) => [
      OverlayLine(from, cursor, dashed: false),
      OverlayPoint(from),
      OverlayPoint(cursor),
    ];
  }
}
