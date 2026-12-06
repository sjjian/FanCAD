import 'package:fancad_command/fancad_command.dart';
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
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final counts = <String, int>{};
    for (final entity in session.document.entities) {
      counts.update(entity.props.layer, (n) => n + 1, ifAbsent: () => 1);
    }
    final layers = [
      for (final layer in session.document.layers.values)
        {
          'name': layer.name,
          'color': cadColorToJson(layer.color),
          'lineType': layer.lineType,
          'visible': layer.visible,
          'frozen': layer.frozen,
          'locked': layer.locked,
          'current': layer.name == session.document.currentLayer,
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
