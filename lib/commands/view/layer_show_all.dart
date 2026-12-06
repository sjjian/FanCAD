import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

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
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final hidden = [
      for (final layer in session.document.layers.values)
        if (!layer.visible) layer,
    ];
    if (hidden.isEmpty) {
      return const CommandResult.ok(message: 'All layers are already on.');
    }
    final committed = editCommand(session, run, 'Show All Layers', (
      transaction,
    ) {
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
