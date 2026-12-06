import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../command.dart';

const _layers = 'Layers';

const _spec = CommandSpec(
  id: 'layer.setCurrent',
  title: 'Set Current Layer',
  category: _layers,
  description: 'Chooses the layer new objects are created on.',
  aliases: ['clayer'],
  inputs: [
    InputDecl(kind: InputKind.text, name: 'name', description: 'Layer name'),
  ],
);

class LayerSetCurrentCommand extends Command {
  const LayerSetCurrentCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final raw = (run.value<String>('name') ?? '').trim();
    final name = context.document.layer(raw)?.name ?? raw;
    if (context.document.layer(name) == null) {
      return CommandResult.failed('There is no layer named "$name".');
    }
    final committed = context.edit('Current Layer', (transaction) {
      transaction.setCurrentLayer(name);
    });
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Current layer is now "$name".',
      transaction: committed,
    );
  }
}
