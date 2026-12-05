import 'package:fancad_command/fancad_command.dart';

import '../command_base.dart';
import 'helpers.dart';

const _category = 'Modify';

/// Deletes a block definition and every reference to it as one undoable step.
class BlockDeleteCommand extends FanCadCommand {
  const BlockDeleteCommand();

  @override
  String get id => 'block.delete';
  @override
  String get title => 'Delete Block';
  @override
  String get category => _category;
  @override
  CommandRisk get risk => CommandRisk.destructive;
  @override
  AiExposure get aiExposure => AiExposure.approvalRequired;
  @override
  String get description =>
      'Deletes a block definition together with every reference to it, '
      'including references nested in other block definitions. Xrefs use '
      'DETACH instead.';
  @override
  List<ParamSpec> get params => const [
    ParamSpec(name: 'name', type: ParamType.text, description: 'Block name'),
  ];

  @override
  Future<CommandResult> run(CommandContext context) async {
    final requested = (await context.resolveText(
      'name',
      context.commandPrompt('BLOCK', context.l10n.prompt_enter_block_name),
    )).trim();
    if (requested.isEmpty) {
      return const CommandResult.failed('Block deletion needs a name.');
    }
    final block = insertableBlock(context.document, requested);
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
    if (context.document.editedBlockName?.toUpperCase() ==
        block.name.toUpperCase()) {
      return const CommandResult.failed(
        'Close the block editor before deleting this block.',
      );
    }

    final inserts = insertsOfBlock(context.document, block.name);
    final hasLockedReference = inserts.any(
      (entity) => !context.document.isLayerEditable(entity.props.layer),
    );
    if (hasLockedReference) {
      return const CommandResult.failed(
        'Unlock the layers of the block references before deleting the block.',
      );
    }

    if (inserts.isNotEmpty || block.entityIds.isNotEmpty) {
      final proceed = await context.services.requestApproval(
        context.l10n.block_delete_approval_title(block.name),
        context.l10n.block_delete_approval_details(
          inserts.length,
          block.entityIds.length,
        ),
      );
      if (!proceed) return const CommandResult.cancelled();
    }

    final ids = [for (final entity in inserts) entity.id];
    final committed = context.edit('Delete Block', (transaction) {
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
