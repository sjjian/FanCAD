import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'helpers.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.block',
  title: 'Block',
  category: _category,
  description:
      'Defines a named block from selected objects and replaces them '
      'with one insert at the base point, so the drawing looks the same '
      'and the definition can be inserted again.',
  aliases: ['b', 'block'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
    InputDecl(kind: InputKind.text, name: 'name', description: 'Block name'),
    InputDecl(
      kind: InputKind.point,
      name: 'base',
      description: 'Insertion base point',
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'description',
      required: false,
      description: 'Optional description shown in the blocks panel',
    ),
  ],
);

class EditBlockCommand extends Command {
  const EditBlockCommand(CommandHost host) : super(host: host);

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return const CommandResult.cancelled();
    final name = (run.value<String>('name') ?? '').trim();
    if (name.isEmpty) {
      return const CommandResult.failed('A block needs a name.');
    }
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
    final base = run.value<Vec2>('base')!;
    final space = session.document.currentBlockName;
    final members = <CadEntity>[];
    for (final id in ids) {
      if (session.document.ownerOf(id) != space) continue;
      final entity = session.document.entity(id);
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
    final description = run.value<String>('description')?.trim() ?? '';
    final committed = editCommand(session, run, 'Block', (transaction) {
      transaction.putBlock(
        BlockRecord(name: name, entityIds: const [], description: description),
      );
      for (final entity in members) {
        transaction
          ..add(entity.transformed(shift).withId(0), blockName: name)
          ..erase(entity.id);
      }
      transaction.add(
        InsertEntity(
          id: 0,
          props: EntityProps(layer: session.document.currentLayer),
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
        if (session.document.entity(id) is InsertEntity) id,
    ];
    // BLOCK ends on the base point pick, so nothing is left for the user to
    // act on. Keeping the insert selected would leave the whole block dashed
    // with grips until the next click on the canvas.
    session.selection.clear();
    // Open the new definition instead: seeing the block on its own is a better
    // confirmation than a line of text, and that is where edits continue.
    // Headless callers (MCP, extensions, a fully-specified AI call) keep the
    // insert on screen and leave the editor closed.
    if (run.interactive) openBlockEditor(session, shell, name);
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Block "$name": ${members.length} object(s) defined.',
      data: {'block': name, 'ids': insertIds},
      transaction: committed,
    );
  }

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) {
    if (current.name != 'base') return null;
    return (cursor) => [OverlayPoint(cursor)];
  }
}
