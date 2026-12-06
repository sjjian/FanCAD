import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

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
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final raw = (run.value<String>('name') ?? '').trim();
    final name = session.document.layer(raw)?.name ?? raw;
    if (session.document.layer(name) == null) {
      return CommandResult.failed('There is no layer named "$name".');
    }
    final committed = editCommand(session, run, 'Current Layer', (transaction) {
      transaction.setCurrentLayer(name);
    });
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Current layer is now "$name".',
      transaction: committed,
    );
  }
}
