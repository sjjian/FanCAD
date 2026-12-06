import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../command.dart';

const _layers = 'Layers';

const _spec = CommandSpec(
  id: 'layer.showAll',
  title: 'Show All Layers',
  category: _layers,
  description: 'Turns every layer back on.',
  aliases: ['layuniso'],
  inputs: [],
);

class LayerShowAllCommand extends Command {
  const LayerShowAllCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final hidden = [
      for (final layer in context.document.layers.values)
        if (!layer.visible) layer,
    ];
    if (hidden.isEmpty) {
      return const CommandResult.ok(message: 'All layers are already on.');
    }
    final committed = context.edit('Show All Layers', (transaction) {
      for (final layer in hidden) {
        transaction.putLayer(layer.copyWith(visible: true));
      }
    });
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Turned on ${hidden.length} layer(s).',
      transaction: committed,
    );
  }
}
