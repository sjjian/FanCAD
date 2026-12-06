import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command_base.dart';
import 'helpers.dart';

const _category = 'Modify';

/// Creates an empty block definition, optionally opening the block editor.
class BlockNewCommand extends FanCadCommand {
  const BlockNewCommand();

  @override
  String get id => 'block.new';
  @override
  String get title => 'New Block';
  @override
  String get category => _category;
  @override
  List<String> get aliases => const ['bnew'];
  @override
  String get description =>
      'Creates an empty block definition. Interactive callers open it in the '
      'block editor; headless callers create the definition only.';
  @override
  List<ParamSpec> get params => const [
    ParamSpec(
      name: 'name',
      type: ParamType.text,
      description: 'Optional block name; BlockN when omitted',
      required: false,
    ),
    ParamSpec(
      name: 'description',
      type: ParamType.text,
      description: 'Optional description shown in the blocks panel',
      required: false,
    ),
  ];

  @override
  Future<CommandResult> run(CommandContext context) async {
    final requested = (context.args.text('name') ?? '').trim();
    final name = requested.isEmpty
        ? _uniqueBlockName(context.document)
        : requested;
    if (name.startsWith('*')) {
      return const CommandResult.failed(
        'Block names that start with * are reserved.',
      );
    }
    final taken = context.document.blocks.keys.any(
      (existing) => existing.toUpperCase() == name.toUpperCase(),
    );
    if (taken) {
      return CommandResult.failed('A block named "$name" already exists.');
    }
    final description = context.args.text('description')?.trim() ?? '';
    final committed = context.edit('Block', (transaction) {
      transaction.putBlock(
        BlockRecord(name: name, entityIds: const [], description: description),
      );
    });
    if (committed == null) {
      return const CommandResult.failed('The block was not created.');
    }
    if (context.input.isInteractive && !_openBlockEditor(context, name)) {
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

/// Moves a block definition's insertion base point to the origin for editing.
///
/// AutoCAD's block editor treats the base point as `(0,0)`. FanCAD stores the
/// same definition with an absolute base point, so entering the editor shifts
/// the definition and every member by the inverse of that point. References
/// stay where they were because the insert transform and the members moved
/// together.
///
/// This is a canonicalization, not a user edit: the transaction is committed
/// for its dimension/`*D` handling but never pushed to history.
bool _normalizeBlockBasePoint(CadDocument document, String name) {
  final block = document.blocks[name];
  if (block == null ||
      block.isLayoutBlock ||
      block.isAnonymous ||
      block.isXref) {
    return false;
  }
  final base = block.basePoint;
  if (base.x == 0 && base.y == 0) return false;
  final shift = Mat3.translation(-base.x, -base.y);
  final transaction = Transaction(document, enforceLayerLocks: false);
  transaction.transformAll(block.entityIds, shift);
  transaction.putBlock(block.copyWith(basePoint: Vec2.zero()));
  transaction.commit();
  document.invalidateCaches();
  return true;
}

bool _openBlockEditor(CommandContext context, String name) {
  final entering = context.document.editedBlockName == null;
  context.selection.clear();
  final normalized = _normalizeBlockBasePoint(context.document, name);
  final edited = context.document.setEditedBlock(name);
  if (normalized || edited) context.services.invalidate();
  if (!edited) return false;
  if (entering) {
    // A layout switch can leave a camera from an earlier edit. Replace it
    // with the view on screen now, which is the one close should restore.
    context.services.dropHeldView();
    context.services.holdView();
  }
  context.services.zoomTo(null);
  return true;
}

class BlockEditCommand extends FanCadCommand {
  const BlockEditCommand();

  @override
  String get id => 'block.edit';
  @override
  String get title => 'Edit Block';
  @override
  String get category => _category;
  @override
  List<String> get aliases => const ['bedit'];
  @override
  String get description =>
      'Opens a block definition on the canvas. New and changed objects '
      'belong to that block, and existing inserts show the update. Layout '
      'blocks and anonymous blocks cannot be opened.';
  @override
  List<ParamSpec> get params => const [
    ParamSpec(name: 'name', type: ParamType.text, description: 'Block name'),
  ];

  @override
  Future<CommandResult> run(CommandContext context) async {
    final requested = (await context.resolveText(
      'name',
      context.commandPrompt('BEDIT', context.l10n.prompt_enter_block_name),
      nameMode: InputNameMode.existing,
      candidates: blockCandidates(context, includeXref: false),
      validator: (raw) => insertableBlock(context.document, raw) == null
          ? InputValidation.reject(context.l10n.block_missing(raw))
          : InputValidation.accept(raw),
    )).trim();
    if (requested.isEmpty) {
      return const CommandResult.failed('BEDIT needs a block name.');
    }
    final block = insertableBlock(context.document, requested);
    if (block == null) {
      return CommandResult.failed(
        'There is no insertable block named "$requested".',
      );
    }
    if (context.document.editedBlockName == block.name) {
      return CommandResult.ok(
        message: 'Already editing block "${block.name}".',
      );
    }
    if (!_openBlockEditor(context, block.name)) {
      return CommandResult.failed('Block "${block.name}" cannot be edited.');
    }
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Editing block "${block.name}".',
      data: {'block': block.name},
    );
  }
}

class BlockCloseCommand extends FanCadCommand {
  const BlockCloseCommand();

  @override
  String get id => 'block.close';
  @override
  String get title => 'Close Block';
  @override
  String get category => _category;
  @override
  List<String> get aliases => const ['bclose'];
  @override
  String get description =>
      'Leaves block editing and returns the canvas to the current layout.';

  @override
  Future<CommandResult> run(CommandContext context) async {
    final name = context.document.editedBlockName;
    if (name == null) {
      context.services.dropHeldView();
      return const CommandResult.ok(message: 'Not editing a block.');
    }
    context.selection.clear();
    context.document.setEditedBlock(null);
    context.services.invalidate();
    if (!context.services.restoreHeldView()) {
      context.services.zoomTo(null);
    }
    return CommandResult.ok(message: 'Closed block "$name".');
  }
}
