import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _category = 'Inquiry';

const _spec = CommandSpec(
  id: 'query.area',
  title: 'Area',
  category: _category,
  description: 'Reports the area and perimeter of the selected closed objects.',
  aliases: ['aa', 'area'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
  ],
);

class QueryAreaCommand extends Command {
  const QueryAreaCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  CommandRisk get risk => CommandRisk.readOnly;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return const CommandResult.cancelled();
    var area = 0.0;
    var perimeter = 0.0;
    var counted = 0;
    for (final id in ids) {
      final entity = context.document.entity(id);
      if (entity == null) continue;
      final each = EditOperations.areaOf(entity).abs();
      if (each == 0) continue;
      area += each;
      perimeter += EditOperations.lengthOf(entity);
      counted++;
    }
    if (counted == 0) {
      return const CommandResult.failed(
        'None of the selected objects enclose an area.',
      );
    }
    return CommandResult(
      status: CommandStatus.ok,
      message:
          'Area = ${area.toStringAsFixed(4)}, '
          'perimeter = ${perimeter.toStringAsFixed(4)} '
          '($counted object(s)).',
      data: {'area': area, 'perimeter': perimeter, 'count': counted},
    );
  }
}
