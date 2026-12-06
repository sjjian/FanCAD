import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'helpers.dart';

const _category = 'Draw';

const _spec = CommandSpec(
  id: 'draw.point',
  title: 'Point',
  category: _category,
  description: 'Places a point marker.',
  aliases: ['po', 'point'],
  inputs: [
    InputDecl(
      kind: InputKind.point,
      name: 'at',
      description: 'Where to place it',
    ),
  ],
);

class DrawPointCommand extends Command {
  const DrawPointCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final at = run.value<Vec2>('at')!;
    return commitDraw(session, run, 'Point', [
      PointEntity(
        id: 0,
        props: EntityProps(layer: session.document.currentLayer),
        position: at,
      ),
    ]);
  }

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) {
    if (current.name != 'at') return null;
    return (cursor) => [OverlayPoint(cursor)];
  }
}
