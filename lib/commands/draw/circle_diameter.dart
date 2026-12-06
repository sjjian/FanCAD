import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'helpers.dart';

const _category = 'Draw';

const _spec = CommandSpec(
  id: 'draw.circle2p',
  title: 'Circle (2 Points)',
  category: _category,
  description:
      'Draws a circle whose diameter is the segment between two '
      'points.',
  inputs: [
    InputDecl(
      kind: InputKind.point,
      name: 'first',
      description: 'One end of the diameter',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'second',
      from: 'first',
      description: 'The other end of the diameter',
    ),
  ],
);

class DrawCircle2pCommand extends Command {
  const DrawCircle2pCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final first = run.value<Vec2>('first')!;
    final second = run.value<Vec2>('second')!;
    final radius = first.distanceTo(second) / 2;
    if (radius <= 0) {
      return const CommandResult.failed('The two points coincide.');
    }
    return commitDraw(session, run, 'Circle', [
      CircleEntity(
        id: 0,
        props: EntityProps(layer: session.document.currentLayer),
        center: first.lerp(second, 0.5),
        radius: radius,
      ),
    ]);
  }
}
