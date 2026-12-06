import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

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
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final raw = (run.value<String>('name') ?? '').trim();
    final name = session.document.layer(raw)?.name ?? raw;
    final layer = session.document.layer(name);
    if (layer == null) {
      return CommandResult.failed('There is no layer named "$name".');
    }
    final visible = run.value<bool>('visible') ?? !layer.visible;
    final committed = editCommand(session, run, 'Layer Visibility', (
      transaction,
    ) {
      transaction.putLayer(layer.copyWith(visible: visible));
    });
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Layer "$name" is now ${visible ? 'on' : 'off'}.',
      transaction: committed,
    );
  }
}
