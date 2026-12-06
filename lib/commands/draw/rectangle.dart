import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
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
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final first = run.value<Vec2>('corner1')!;
    final second = run.value<Vec2>('corner2')!;
    final rectangle = EditOperations.rectangle(
      first,
      second,
      props: EntityProps(layer: context.document.currentLayer),
    );
    if (rectangle == null) {
      return const CommandResult.failed('The rectangle has no area.');
    }
    return commitDraw(context, 'Rectangle', [rectangle]);
  }
}
