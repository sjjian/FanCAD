import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../command.dart';

const _layers = 'Layers';

const _spec = CommandSpec(
  id: 'layer.isolate',
  title: 'Isolate Layer',
  category: _layers,
  description: 'Turns off every layer except the named one.',
  aliases: ['layiso'],
  inputs: [
    InputDecl(kind: InputKind.text, name: 'name', description: 'Layer name'),
  ],
);

class LayerIsolateCommand extends Command {
  const LayerIsolateCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final raw = (run.value<String>('name') ?? '').trim();
    final name = context.document.layer(raw)?.name ?? raw;
    if (context.document.layer(name) == null) {
      return CommandResult.failed('There is no layer named "$name".');
    }
    final committed = context.edit('Isolate Layer', (transaction) {
      for (final layer in context.document.layers.values) {
        transaction.putLayer(layer.copyWith(visible: layer.name == name));
      }
    });
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Isolated layer "$name".',
      transaction: committed,
    );
  }
}
