import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _category = 'Inquiry';

const _spec = CommandSpec(
  id: 'query.layers',
  title: 'List Layers',
  category: _category,
  description: 'Returns every layer with its state and object count.',
  inputs: [],
);

class QueryLayersCommand extends Command {
  const QueryLayersCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  CommandRisk get risk => CommandRisk.readOnly;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final counts = <String, int>{};
    for (final entity in context.document.entities) {
      counts.update(entity.props.layer, (n) => n + 1, ifAbsent: () => 1);
    }
    final layers = [
      for (final layer in context.document.layers.values)
        {
          'name': layer.name,
          'color': cadColorToJson(layer.color),
          'lineType': layer.lineType,
          'visible': layer.visible,
          'frozen': layer.frozen,
          'locked': layer.locked,
          'current': layer.name == context.document.currentLayer,
          'count': counts[layer.name] ?? 0,
        },
    ];
    return CommandResult(
      status: CommandStatus.ok,
      message: '${layers.length} layer(s).',
      data: {'layers': layers},
    );
  }
}
