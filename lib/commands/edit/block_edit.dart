import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'helpers.dart';

const _category = 'Modify';

const _newSpec = CommandSpec(
  id: 'block.new',
  title: 'New Block',
  category: _category,
  description:
      'Creates an empty block definition. Interactive callers open it in the '
      'block editor; headless callers create the definition only.',
  aliases: ['bnew'],
  inputs: [
    InputDecl(
      kind: InputKind.text,
      name: 'name',
      required: false,
      description: 'Optional block name; BlockN when omitted',
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'description',
      required: false,
      description: 'Optional description shown in the blocks panel',
    ),
  ],
);

const _editSpec = CommandSpec(
  id: 'block.edit',
  title: 'Edit Block',
  category: _category,
  description:
      'Opens a block definition on the canvas. New and changed objects '
      'belong to that block, and existing inserts show the update. Layout '
      'blocks and anonymous blocks cannot be opened.',
  aliases: ['bedit'],
  inputs: [
    InputDecl(kind: InputKind.text, name: 'name', description: 'Block name'),
  ],
);

const _closeSpec = CommandSpec(
  id: 'block.close',
  title: 'Close Block',
  category: _category,
  description:
      'Leaves block editing and returns the canvas to the current layout.',
  aliases: ['bclose'],
  inputs: [],
);

/// Creates an empty block definition, optionally opening the block editor.
class BlockNewCommand extends Command {
  const BlockNewCommand(CommandHost host) : super(host: host);

  @override
  CommandSpec get spec => _newSpec;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final requested = (run.value<String>('name') ?? '').trim();
    final name = requested.isEmpty
        ? _uniqueBlockName(session.document)
        : requested;
    if (name.startsWith('*')) {
      return const CommandResult.failed(
        'Block names that start with * are reserved.',
      );
    }
    final taken = session.document.blocks.keys.any(
      (existing) => existing.toUpperCase() == name.toUpperCase(),
    );
    if (taken) {
      return CommandResult.failed('A block named "$name" already exists.');
    }
    final description = run.value<String>('description')?.trim() ?? '';
    final committed = editCommand(session, run, 'Block', (transaction) {
      transaction.putBlock(
        BlockRecord(name: name, entityIds: const [], description: description),
      );
    });
    if (committed == null) {
      return const CommandResult.failed('The block was not created.');
    }
    if (run.interactive && !openBlockEditor(session, shell, name)) {
      return CommandResult.failed('Block "$name" cannot be edited.');
    }
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Created empty block "$name".',
      data: {'block': name},
      transaction: committed,
    );
  }

  static String _uniqueBlockName(CadDocument document) {
    for (var index = 1; ; index++) {
      final candidate = 'Block$index';
      final taken = document.blocks.keys.any(
        (name) => name.toUpperCase() == candidate.toUpperCase(),
      );
      if (!taken) return candidate;
    }
  }
}

class BlockEditCommand extends Command {
  const BlockEditCommand(CommandHost host) : super(host: host);

  @override
  CommandSpec get spec => _editSpec;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final requested = (run.value<String>('name') ?? '').trim();
    if (requested.isEmpty) {
      return const CommandResult.failed('BEDIT needs a block name.');
    }
    final block = insertableBlock(session.document, requested);
    if (block == null) {
      return CommandResult.failed(
        'There is no insertable block named "$requested".',
      );
    }
    if (session.document.editedBlockName == block.name) {
      return CommandResult.ok(
        message: 'Already editing block "${block.name}".',
      );
    }
    if (!openBlockEditor(session, shell, block.name)) {
      return CommandResult.failed('Block "${block.name}" cannot be edited.');
    }
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Editing block "${block.name}".',
      data: {'block': block.name},
    );
  }
}

class BlockCloseCommand extends Command {
  const BlockCloseCommand(CommandHost host) : super(host: host);

  @override
  CommandSpec get spec => _closeSpec;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final name = session.document.editedBlockName;
    if (name == null) {
      shell.dropHeldView();
      return const CommandResult.ok(message: 'Not editing a block.');
    }
    session.selection.clear();
    session.document.setEditedBlock(null);
    shell.invalidate();
    if (!shell.restoreHeldView()) {
      shell.zoomTo(null);
    }
    return CommandResult.ok(message: 'Closed block "$name".');
  }
}
