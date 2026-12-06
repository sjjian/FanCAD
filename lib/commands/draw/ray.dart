import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'helpers.dart';

const _category = 'Draw';

const _spec = CommandSpec(
  id: 'draw.ray',
  title: 'Ray',
  category: _category,
  description:
      'Draws a semi-infinite ray from a start point through a second point. '
      'Unlike XLINE, it has a beginning.',
  aliases: ['ray'],
  inputs: [
    InputDecl(
      kind: InputKind.point,
      name: 'origin',
      description: 'Start of the ray',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'through',
      from: 'origin',
      description: 'A point the ray passes through',
    ),
  ],
);

class DrawRayCommand extends Command {
  const DrawRayCommand();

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
        'The two points coincide, so the ray has no direction.',
      );
    }
    return commitDraw(session, run, 'Ray', [
      RayEntity(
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
    return (cursor) => [OverlayLine(origin, cursor), OverlayPoint(origin)];
  }
}
