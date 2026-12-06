import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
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
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final origin = run.value<Vec2>('origin')!;
    final through = run.value<Vec2>('through')!;
    final direction = through - origin;
    if (direction.lengthSquared < 1e-20) {
      return const CommandResult.failed(
        'The two points coincide, so the ray has no direction.',
      );
    }
    return commitDraw(context, 'Ray', [
      RayEntity(
        id: 0,
        props: EntityProps(layer: context.document.currentLayer),
        origin: origin,
        direction: direction,
      ),
    ]);
  }
}
