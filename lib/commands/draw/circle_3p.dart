import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import '../preview.dart';

import '../command.dart';
import 'helpers.dart';

const _category = 'Draw';

const _spec = CommandSpec(
  id: 'draw.circle3p',
  title: 'Circle (3 Points)',
  category: _category,
  description:
      'Draws the unique circle that passes through three specified points.',
  aliases: ['c3p'],
  inputs: [
    InputDecl(
      kind: InputKind.point,
      name: 'first',
      description: 'First point on the circle',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'second',
      from: 'first',
      description: 'Second point on the circle',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'third',
      from: 'second',
      description: 'Third point on the circle',
    ),
  ],
);

class DrawCircle3pCommand extends Command {
  const DrawCircle3pCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final first = run.value<Vec2>('first')!;
    final second = run.value<Vec2>('second')!;
    final third = run.value<Vec2>('third')!;
    final circle = EditOperations.circleThrough(
      first,
      second,
      third,
      props: EntityProps(layer: session.document.currentLayer),
    );
    if (circle == null) {
      return const CommandResult.failed(
        'The three points are collinear, so they do not define a circle.',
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
    if (current.name != 'third') return null;
    final first = partial.value<Vec2>('first');
    final second = partial.value<Vec2>('second');
    if (first == null || second == null) return null;
    return (cursor) {
      final circle = EditOperations.circleThrough(first, second, cursor);
      if (circle == null) {
        return [OverlayLine(first, cursor), OverlayLine(second, cursor)];
      }
      return previewOutline(document, circle);
    };
  }
}
