import 'package:fancad_command/fancad_command.dart';

import '../command_base.dart';
import 'helpers.dart';

const _category = 'Modify';

/// Changes a block's name or description as one undoable step.
class BlockUpdateCommand extends FanCadCommand {
  const BlockUpdateCommand();

  @override
  String get id => 'block.update';
  @override
  String get title => 'Edit Block Info';
  @override
  String get category => _category;
  @override
  List<String> get aliases => const ['binfo'];
  @override
  String get description =>
      'Changes a block name or description. A new name updates every '
      'reference and keeps its attributes. Xrefs and layout blocks are '
      'read-only. Omit a parameter to leave it unchanged.';
  @override
  List<ParamSpec> get params => const [
    ParamSpec(name: 'name', type: ParamType.text, description: 'Current name'),
    ParamSpec(
      name: 'newName',
      type: ParamType.text,
      description: 'New name; omit to keep the current one',
      required: false,
    ),
    ParamSpec(
      name: 'description',
      type: ParamType.text,
      description: 'New description; empty clears it',
      required: false,
    ),
  ];

  @override
  Future<CommandResult> run(CommandContext context) async {
    final requested = (await context.resolveText(
      'name',
      context.commandPrompt('BLOCK', context.l10n.prompt_enter_block_name),
    )).trim();
    if (requested.isEmpty) {
      return const CommandResult.failed('Block information needs a name.');
    }
    final block = insertableBlock(context.document, requested);
    if (block == null) {
      return CommandResult.failed(
        'There is no insertable block named "$requested".',
      );
    }
    if (block.isXref) {
      return const CommandResult.failed('Xref block information is read-only.');
    }

    final hasNewName = context.args.has('newName');
    final newName = hasNewName
        ? (context.args.text('newName') ?? '').trim()
        : block.name;
    if (hasNewName && newName.isEmpty) {
      return const CommandResult.failed('The new block name is empty.');
    }
    if (newName.startsWith('*')) {
      return const CommandResult.failed(
        'Block names that start with * are reserved.',
      );
    }
    final renaming = newName != block.name;
    if (renaming) {
      final taken = context.document.blocks.keys.any(
        (existing) =>
            existing.toUpperCase() == newName.toUpperCase() &&
            existing.toUpperCase() != block.name.toUpperCase(),
      );
      if (taken) {
        return CommandResult.failed('A block named "$newName" already exists.');
      }
    }

    final hasDescription = context.args.has('description');
    if (!hasNewName && !hasDescription) {
      return const CommandResult.failed(
        'block.update needs a new name or description.',
      );
    }
    final description = hasDescription
        ? (context.args.text('description') ?? '').trim()
        : block.description;
    final descriptionChanged = description != block.description;
    if (!renaming && !descriptionChanged) {
      return CommandResult.ok(message: 'Block "${block.name}" is unchanged.');
    }

    final inserts = insertsOfBlock(context.document, block.name);
    final committed = context.edit('Edit Block Info', (transaction) {
      if (renaming && !transaction.renameBlock(block.name, newName)) return;
      if (renaming) {
        for (final entity in inserts) {
          if (entity.blockName == newName) continue;
          transaction.modify(insertWithBlockName(entity, newName));
        }
      }
      final current = context.document.blocks[newName];
      if (current != null && current.description != description) {
        transaction.putBlock(current.copyWith(description: description));
      }
    });
    if (committed == null) {
      return const CommandResult.failed('The block information was not saved.');
    }
    final changes = [
      if (renaming) 'renamed to "$newName"',
      if (descriptionChanged) 'description updated',
    ].join(' and ');
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Block "${block.name}" $changes.',
      data: {
        'from': block.name,
        'to': newName,
        'description': description,
        'inserts': inserts.length,
      },
      transaction: committed,
    );
  }
}
