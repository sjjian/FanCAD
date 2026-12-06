import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../l10n/l10n.dart';
import '../command.dart';
import 'helpers.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'block.delete',
  title: 'Delete Block',
  category: _category,
  description:
      'Deletes a block definition together with every reference to it, '
      'including references nested in other block definitions. Xrefs use '
      'DETACH instead.',
  inputs: [
    InputDecl(kind: InputKind.text, name: 'name', description: 'Block name'),
  ],
);

class BlockDeleteCommand extends Command {
  const BlockDeleteCommand(CommandHost host) : super(host: host);

  @override
  CommandSpec get spec => _spec;

  @override
  CommandRisk get risk => CommandRisk.destructive;

  @override
  Future<CommandResult> execute(DocumentSession session, CommandParams run) async {
    final requested = (run.value<String>('name') ?? '').trim();
    if (requested.isEmpty) {
      return const CommandResult.failed('Block deletion needs a name.');
    }
    final block = insertableBlock(session.document, requested);
    if (block == null) {
      return CommandResult.failed(
        'There is no insertable block named "$requested".',
      );
    }
    if (block.isXref) {
      return const CommandResult.failed(
        'External references cannot be deleted; detach them instead.',
      );
    }
    if (session.document.editedBlockName?.toUpperCase() ==
        block.name.toUpperCase()) {
      return const CommandResult.failed(
        'Close the block editor before deleting this block.',
      );
    }

    final inserts = insertsOfBlock(session.document, block.name);
    final hasLockedReference = inserts.any(
      (entity) => !session.document.isLayerEditable(entity.props.layer),
    );
    if (hasLockedReference) {
      return const CommandResult.failed(
        'Unlock the layers of the block references before deleting the block.',
      );
    }

    if (inserts.isNotEmpty || block.entityIds.isNotEmpty) {
      final proceed = await shell.requestApproval(
        l10n.block_delete_approval_title(block.name),
        l10n.block_delete_approval_details(
          inserts.length,
          block.entityIds.length,
        ),
      );
      if (!proceed) return const CommandResult.cancelled();
    }

    final ids = [for (final entity in inserts) entity.id];
    final committed = editCommand(session, run, 'Delete Block', (transaction) {
      transaction
        ..eraseAll(ids)
        ..removeBlock(block.name);
    });
    if (committed == null) {
      return const CommandResult.failed('The block was not deleted.');
    }
    return CommandResult(
      status: CommandStatus.ok,
      message:
          'Deleted block "${block.name}", ${ids.length} reference(s) and '
          '${block.entityIds.length} object(s).',
      transaction: committed,
    );
  }
}
