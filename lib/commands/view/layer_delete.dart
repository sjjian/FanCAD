import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _layers = 'Layers';

const _spec = CommandSpec(
  id: 'layer.delete',
  title: 'Delete Layer',
  category: _layers,
  description:
      'Deletes a layer and everything on it. The layer named 0 cannot be '
      'deleted.',
  inputs: [
    InputDecl(kind: InputKind.text, name: 'name', description: 'Layer name'),
  ],
);

class LayerDeleteCommand extends Command {
  const LayerDeleteCommand(CommandHost host) : super(host: host);

  @override
  CommandSpec get spec => _spec;

  @override
  CommandRisk get risk => CommandRisk.destructive;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final raw = (run.value<String>('name') ?? '').trim();
    final name = session.document.layer(raw)?.name ?? raw;
    if (name == '0' || name.toLowerCase() == 'defpoints') {
      return const CommandResult.failed('This layer cannot be deleted.');
    }
    if (session.document.layer(name) == null) {
      return CommandResult.failed('There is no layer named "$name".');
    }
    final victims = [
      for (final entity in session.document.entities)
        if (entity.props.layer == name) entity.id,
    ];
    if (victims.isNotEmpty) {
      final proceed = await shell.requestApproval(
        'Delete layer "$name"?',
        'This also deletes ${victims.length} object(s) on that layer.',
      );
      if (!proceed) return const CommandResult.cancelled();
    }
    final committed = editCommand(session, run, 'Delete Layer', (transaction) {
      if (session.document.currentLayer == name) {
        transaction.setCurrentLayer('0');
      }
      transaction
        ..eraseAll(victims)
        ..removeLayer(name);
    });
    if (committed == null) {
      return const CommandResult.failed('The layer was not deleted.');
    }
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Deleted layer "$name" and ${victims.length} object(s).',
      transaction: committed,
    );
  }
}
