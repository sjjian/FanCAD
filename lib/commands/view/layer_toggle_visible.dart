import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../command.dart';

const _layers = 'Layers';

const _spec = CommandSpec(
  id: 'layer.toggleVisible',
  title: 'Toggle Layer Visibility',
  category: _layers,
  description: 'Turns a layer on or off.',
  inputs: [
    InputDecl(kind: InputKind.text, name: 'name', description: 'Layer name'),
    InputDecl(
      kind: InputKind.confirm,
      name: 'visible',
      description: 'Omit to toggle',
      required: false,
    ),
  ],
);

class LayerToggleVisibleCommand extends Command {
  const LayerToggleVisibleCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final raw = (run.value<String>('name') ?? '').trim();
    final name = context.document.layer(raw)?.name ?? raw;
    final layer = context.document.layer(name);
    if (layer == null) {
      return CommandResult.failed('There is no layer named "$name".');
    }
    final visible = run.value<bool>('visible') ?? !layer.visible;
    final committed = context.edit('Layer Visibility', (transaction) {
      transaction.putLayer(layer.copyWith(visible: visible));
    });
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Layer "$name" is now ${visible ? 'on' : 'off'}.',
      transaction: committed,
    );
  }
}
