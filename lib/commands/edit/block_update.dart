import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'helpers.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'block.update',
  title: 'Edit Block Info',
  category: _category,
  description:
      'Changes a block name or description. A new name updates every '
      'reference and keeps its attributes. Xrefs and layout blocks are '
      'read-only. Omit a parameter to leave it unchanged.',
  aliases: ['binfo'],
  inputs: [
    InputDecl(kind: InputKind.text, name: 'name', description: 'Current name'),
    InputDecl(
      kind: InputKind.text,
      name: 'newName',
      required: false,
      description: 'New name; omit to keep the current one',
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'description',
      required: false,
      description: 'New description; empty clears it',
    ),
  ],
);

/// Changes a block's name or description as one undoable step.
class BlockUpdateCommand extends Command {
  const BlockUpdateCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final requested = (run.value<String>('name') ?? '').trim();
    if (requested.isEmpty) {
      return const CommandResult.failed('Block information needs a name.');
    }
    final block = insertableBlock(session.document, requested);
    if (block == null) {
      return CommandResult.failed(
        'There is no insertable block named "$requested".',
      );
    }
    if (block.isXref) {
      return const CommandResult.failed('Xref block information is read-only.');
    }

    final hasNewName = run.has('newName');
    final newName = hasNewName
        ? (run.value<String>('newName') ?? '').trim()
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
      final taken = session.document.blocks.keys.any(
        (existing) =>
            existing.toUpperCase() == newName.toUpperCase() &&
            existing.toUpperCase() != block.name.toUpperCase(),
      );
      if (taken) {
        return CommandResult.failed('A block named "$newName" already exists.');
      }
    }

    final hasDescription = run.has('description');
    if (!hasNewName && !hasDescription) {
      return const CommandResult.failed(
        'block.update needs a new name or description.',
      );
    }
    final description = hasDescription
        ? (run.value<String>('description') ?? '').trim()
        : block.description;
    final descriptionChanged = description != block.description;
    if (!renaming && !descriptionChanged) {
      return CommandResult.ok(message: 'Block "${block.name}" is unchanged.');
    }

    final inserts = insertsOfBlock(session.document, block.name);
    final committed = editCommand(session, run, 'Edit Block Info', (
      transaction,
    ) {
      if (renaming && !transaction.renameBlock(block.name, newName)) return;
      if (renaming) {
        for (final entity in inserts) {
          if (entity.blockName == newName) continue;
          transaction.modify(insertWithBlockName(entity, newName));
        }
      }
      final current = session.document.blocks[newName];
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
