import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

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
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final raw = (run.value<String>('name') ?? '').trim();
    final name = session.document.layer(raw)?.name ?? raw;
    if (session.document.layer(name) == null) {
      return CommandResult.failed('There is no layer named "$name".');
    }
    final committed = editCommand(session, run, 'Isolate Layer', (transaction) {
      for (final layer in session.document.layers.values) {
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
