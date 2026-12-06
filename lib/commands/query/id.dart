import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _category = 'Inquiry';

const _spec = CommandSpec(
  id: 'query.id',
  title: 'ID Point',
  category: _category,
  description:
      'Reports the X and Y coordinates of a point. Use this when you need '
      'a location, not a distance between two locations.',
  aliases: ['id'],
  inputs: [
    InputDecl(
      kind: InputKind.point,
      name: 'at',
      description: 'The point to identify',
    ),
  ],
);

class QueryIdCommand extends Command {
  const QueryIdCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  CommandRisk get risk => CommandRisk.readOnly;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final at = run.value<Vec2>('at')!;
    context.write(
      '  X = ${at.x.toStringAsFixed(4)}  Y = ${at.y.toStringAsFixed(4)}',
    );
    return CommandResult(
      status: CommandStatus.ok,
      message: 'X = ${at.x.toStringAsFixed(4)}, Y = ${at.y.toStringAsFixed(4)}',
      data: {'x': at.x, 'y': at.y},
    );
  }
}
