import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command_base.dart';
import 'helpers.dart';

const _category = 'Modify';

class EditBlockCommand extends FanCadCommand {
  const EditBlockCommand();

  @override
  String get id => 'edit.block';
  @override
  String get title => 'Block';
  @override
  String get category => _category;
  @override
  List<String> get aliases => const ['b', 'block'];
  @override
  String get description =>
      'Defines a named block from selected objects and replaces them '
      'with one insert at the base point, so the drawing looks the same '
      'and the definition can be inserted again.';
  @override
  List<CommandParam> get params => const [
    SelectionInputSpec(name: 'ids', description: 'Entities to operate on'),
    TextInputSpec(name: 'name', description: 'Block name'),
    PointInputSpec(name: 'base', description: 'Insertion base point'),
    TextInputSpec(
      name: 'description',
      description: 'Optional description shown in the blocks panel',
      required: false,
    ),
  ];

  @override
  Future<CommandResult> run(CommandContext context) async {
    final ids = await context.resolveSelection(
      'ids',
      context.commandPrompt(context.l10n.prompt_select_objects),
    );
    if (ids.isEmpty) return const CommandResult.cancelled();
    final name = (await context.resolveText(
      'name',
      context.commandPrompt(context.l10n.prompt_enter_block_name),
      nameMode: InputNameMode.newName,
      validator: (raw) {
        final value = raw.trim();
        if (value.isEmpty) {
          return InputValidation.reject(context.l10n.block_name_required);
        }
        if (value.startsWith('*')) {
          return InputValidation.reject(context.l10n.block_name_reserved);
        }
        final taken = context.document.blocks.keys.any(
          (existing) => existing.toUpperCase() == value.toUpperCase(),
        );
        return taken
            ? InputValidation.reject(context.l10n.block_already_exists(value))
            : InputValidation.accept(value);
      },
    )).trim();
    if (name.isEmpty) {
      return const CommandResult.failed('A block needs a name.');
    }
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
    final base = await context.resolvePoint(
      'base',
      context.commandPrompt(context.l10n.prompt_specify_insertion_base),
    );
    final space = context.document.currentBlockName;
    final members = <CadEntity>[];
    for (final id in ids) {
      if (context.document.ownerOf(id) != space) continue;
      final entity = context.document.entity(id);
      if (entity == null) continue;
      members.add(entity);
    }
    if (members.isEmpty) {
      return const CommandResult.failed(
        'None of the selected objects can be turned into a block.',
      );
    }
    // Store the definition with its base point at the origin, exactly as the
    // block editor shows it. The insert still lands on the picked base, so the
    // drawing looks unchanged.
    final shift = Mat3.translation(-base.x, -base.y);
    final committed = context.edit('Block', (transaction) {
      transaction.putBlock(
        BlockRecord(
          name: name,
          entityIds: const [],
          description: context.args.text('description')?.trim() ?? '',
        ),
      );
      for (final entity in members) {
        transaction
          ..add(entity.transformed(shift).withId(0), blockName: name)
          ..erase(entity.id);
      }
      transaction.add(
        InsertEntity(
          id: 0,
          props: EntityProps(layer: context.document.currentLayer),
          blockName: name,
          position: base,
          attributes: {
            for (final entity in members)
              if (entity is AttdefEntity && entity.defaultValue.isNotEmpty)
                entity.tag: entity.defaultValue,
          },
        ),
      );
    });
    if (committed == null) {
      return const CommandResult.failed('The block was not created.');
    }
    final insertIds = [
      for (final id in committed.change.added)
        if (context.document.entity(id) is InsertEntity) id,
    ];
    // BLOCK ends on the base point pick, so nothing is left for the user to
    // act on. Keeping the insert selected would leave the whole block dashed
    // with grips until the next click on the canvas.
    context.selection.clear();
    // Open the new definition instead: seeing the block on its own is a better
    // confirmation than a line of text, and that is where edits continue.
    // Headless callers (MCP, extensions, a fully-specified AI call) keep the
    // insert on screen and leave the editor closed.
    if (context.input.isInteractive) openBlockEditor(context, name);
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Block "$name": ${members.length} object(s) defined.',
      data: {'block': name, 'ids': insertIds},
      transaction: committed,
    );
  }
}
