import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'helpers.dart';

const _category = 'Draw';

const _spec = CommandSpec(
  id: 'draw.xline',
  title: 'Construction Line',
  category: _category,
  description:
      'Draws an infinite construction line through a point in a given '
      'direction. The second point only sets the angle; both sides extend '
      'without end.',
  aliases: ['xl', 'xline'],
  inputs: [
    InputDecl(
      kind: InputKind.point,
      name: 'origin',
      description: 'A point on the line',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'through',
      from: 'origin',
      description: 'A second point that sets the direction',
    ),
  ],
);

class DrawXlineCommand extends Command {
  const DrawXlineCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final origin = run.value<Vec2>('origin')!;
    final through = run.value<Vec2>('through')!;
    final direction = through - origin;
    if (direction.lengthSquared < 1e-20) {
      return const CommandResult.failed(
        'The two points coincide, so the line has no direction.',
      );
    }
    return commitDraw(session, run, 'Xline', [
      XLineEntity(
        id: 0,
        props: EntityProps(layer: session.document.currentLayer),
        origin: origin,
        direction: direction,
      ),
    ]);
  }

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) {
    if (current.name != 'through') return null;
    final origin = partial.value<Vec2>('origin');
    if (origin == null) return null;
    return (cursor) {
      final delta = cursor - origin;
      return [OverlayLine(origin - delta, cursor), OverlayPoint(origin)];
    };
  }
}
