import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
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
  ],
);

class DrawLineCommand extends Command {
  const DrawLineCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  String? get icon => 'line';

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final props = EntityProps(layer: context.document.currentLayer);
    final created = <CadEntity>[];
    final vertices = run.extra<List<Vec2>>('vertices');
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
      if ((run.extra<bool>('closed') ?? false) &&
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
    return commitDraw(context, 'Line', created);
  }
}
