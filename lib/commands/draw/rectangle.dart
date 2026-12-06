import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'helpers.dart';

const _category = 'Draw';

const _spec = CommandSpec(
  id: 'draw.rectangle',
  title: 'Rectangle',
  category: _category,
  description: 'Draws an axis-aligned rectangle as a closed polyline.',
  aliases: ['rec', 'rectang', 'rectangle'],
  inputs: [
    InputDecl(
      kind: InputKind.point,
      name: 'corner1',
      description: 'First corner',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'corner2',
      from: 'corner1',
      description: 'Opposite corner',
    ),
  ],
);

class DrawRectangleCommand extends Command {
  const DrawRectangleCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  String? get icon => 'rectangle';

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final first = run.value<Vec2>('corner1')!;
    final second = run.value<Vec2>('corner2')!;
    final rectangle = EditOperations.rectangle(
      first,
      second,
      props: EntityProps(layer: session.document.currentLayer),
    );
    if (rectangle == null) {
      return const CommandResult.failed('The rectangle has no area.');
    }
    return commitDraw(session, run, 'Rectangle', [rectangle]);
  }

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) {
    if (current.name != 'corner2') return null;
    final first = partial.value<Vec2>('corner1');
    if (first == null) return null;
    return (cursor) => [OverlayRect(first, cursor)];
  }
}
