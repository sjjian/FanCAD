import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _layers = 'Layers';

const _spec = CommandSpec(
  id: 'layer.toggleLock',
  title: 'Toggle Layer Lock',
  category: _layers,
  description:
      'Locks or unlocks a layer. Objects on a locked layer stay visible but '
      'cannot be modified.',
  inputs: [
    InputDecl(kind: InputKind.text, name: 'name', description: 'Layer name'),
    InputDecl(
      kind: InputKind.confirm,
      name: 'locked',
      description: 'Omit to toggle',
      required: false,
    ),
  ],
);

class LayerToggleLockCommand extends Command {
  const LayerToggleLockCommand();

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
    final locked = run.value<bool>('locked') ?? !layer.locked;
    final committed = editCommand(session, run, 'Layer Lock', (transaction) {
      transaction.putLayer(layer.copyWith(locked: locked));
    });
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Layer "$name" is now ${locked ? 'locked' : 'unlocked'}.',
      transaction: committed,
    );
  }
}
