import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'helpers.dart';

const _category = 'Draw';

const _spec = CommandSpec(
  id: 'draw.line',
  title: 'Line',
  category: _category,
  description:
      'Draws one or more connected straight line segments. Supply start and '
      'end to draw a single segment non-interactively.',
  aliases: ['l', 'line'],
  inputs: [
    InputDecl(
      kind: InputKind.point,
      name: 'start',
      description: 'Start of the first segment',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'end',
      from: 'start',
      description: 'End of the first segment',
    ),
    InputDecl(
      kind: InputKind.points,
      name: 'vertices',
      required: false,
      interactive: true,
      description: 'Full vertex run collected by the canvas adapter',
    ),
    InputDecl(
      kind: InputKind.confirm,
      name: 'closed',
      required: false,
      description: 'Close the run back to its first vertex',
    ),
  ],
);

class DrawLineCommand extends Command {
  const DrawLineCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  String? get icon => 'line';

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final props = EntityProps(layer: session.document.currentLayer);
    final created = <CadEntity>[];
    final vertices = run.value<List<Vec2>>('vertices');
    if (vertices != null && vertices.length >= 2) {
      for (var i = 0; i + 1 < vertices.length; i++) {
        if (vertices[i].distanceTo(vertices[i + 1]) > 1e-12) {
          created.add(
            LineEntity(
              id: 0,
              props: props,
              start: vertices[i],
              end: vertices[i + 1],
            ),
          );
        }
      }
      if ((run.value<bool>('closed') ?? false) &&
          vertices.length >= 3 &&
          vertices.last.distanceTo(vertices.first) > 1e-12) {
        created.add(
          LineEntity(
            id: 0,
            props: props,
            start: vertices.last,
            end: vertices.first,
          ),
        );
      }
    } else {
      final start = run.value<Vec2>('start')!;
      final end = run.value<Vec2>('end')!;
      if (start.distanceTo(end) > 1e-12) {
        created.add(LineEntity(id: 0, props: props, start: start, end: end));
      }
    }
    if (created.isEmpty) return const CommandResult.cancelled();
    return commitDraw(session, run, 'Line', created);
  }

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) {
    if (current.name != 'end') return null;
    final start = partial.value<Vec2>('start');
    if (start == null) return null;
    return (cursor) => [OverlayLine(start, cursor, dashed: false)];
  }
}
