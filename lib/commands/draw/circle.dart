import 'package:fancad_command/fancad_command.dart';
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
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final center = run.value<Vec2>('center')!;
    final radius = run.value<double>('radius')!;
    if (radius <= 0) {
      return const CommandResult.failed('The radius must be positive.');
    }
    return commitDraw(session, run, 'Circle', [
      CircleEntity(
        id: 0,
        props: EntityProps(layer: session.document.currentLayer),
        center: center,
        radius: radius,
      ),
    ]);
  }

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) {
    if (current.name != 'radius') return null;
    final center = partial.value<Vec2>('center');
    if (center == null) return null;
    return (cursor) => [
      OverlayArc(center: center, radius: center.distanceTo(cursor)),
      OverlayLine(center, cursor),
    ];
  }
}
