import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'helpers.dart';

const _category = 'Draw';

const _spec = CommandSpec(
  id: 'draw.arc',
  title: 'Arc',
  category: _category,
  description:
      'Draws a circular arc through three points: start, a point on the arc, '
      'and end.',
  aliases: ['a', 'arc'],
  inputs: [
    InputDecl(
      kind: InputKind.point,
      name: 'start',
      description: 'Start of the arc',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'via',
      from: 'start',
      description: 'A point the arc passes through',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'end',
      from: 'via',
      description: 'End of the arc',
    ),
  ],
);

class DrawArcCommand extends Command {
  const DrawArcCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  String? get icon => 'arc';

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final start = run.value<Vec2>('start')!;
    final via = run.value<Vec2>('via')!;
    final end = run.value<Vec2>('end')!;
    final props = EntityProps(layer: context.document.currentLayer);
    final arc = EditOperations.arcThrough(start, via, end, props: props);
    if (arc == null) {
      // Three collinear points describe a straight line. Producing the line is
      // more useful than refusing, and it is what the user drew.
      return commitDraw(
        context,
        'Line',
        [LineEntity(id: 0, props: props, start: start, end: end)],
        message: 'The three points were collinear, so a line was drawn.',
      );
    }
    return commitDraw(context, 'Arc', [arc]);
  }
}
