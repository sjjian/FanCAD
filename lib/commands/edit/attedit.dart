import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.attedit',
  title: 'Edit Attributes',
  category: _category,
  description:
      'Changes the values on a block reference. Constant tags stay as '
      'the definition wrote them.',
  aliases: ['attedit', 'eattedit'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
    // `value` stays the first text parameter. A prompt takes the next unused
    // text argument, so a supplied `tag` would otherwise become the new value
    // and the command line would never ask.
    InputDecl(
      kind: InputKind.text,
      name: 'value',
      required: false,
      description: 'New value for that tag',
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'tag',
      required: false,
      description: 'Attribute tag to change',
    ),
    InputDecl(
      kind: InputKind.json,
      name: 'values',
      required: false,
      description: 'Tag to new value, applied in one undo',
    ),
  ],
);

class EditAtteditCommand extends Command {
  const EditAtteditCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    final inserts = [
      for (final id in ids)
        if (context.document.entity(id) is InsertEntity)
          context.document.entity(id)! as InsertEntity,
    ];
    if (inserts.isEmpty) {
      return const CommandResult.failed('ATTEDIT needs a block reference.');
    }
    final supplied =
        _stringMap(run.value<Object?>('values')) ??
        run.extra<Map<String, String>>('attributeUpdates');
    final tag = run.value<String>('tag')?.trim();
    final hasValue = run.has('value');
    final value = run.value<String>('value');
    final updates = <InsertEntity>[];
    var sawEditable = false;
    for (final insert in inserts) {
      final editable = [
        for (final def in context.document.attdefsOf(insert.blockName))
          if (!def.constant) def,
      ];
      if (editable.isEmpty) continue;
      sawEditable = true;
      final next = Map<String, String>.from(insert.attributes);
      if (supplied != null) {
        for (final entry in supplied.entries) {
          final def = _definitionFor(editable, entry.key);
          if (def == null) continue;
          next[def.tag] = entry.value;
        }
      } else if (tag != null && tag.isNotEmpty) {
        final def = _definitionFor(editable, tag);
        if (def == null) continue;
        if (!hasValue) continue;
        next[def.tag] = value ?? '';
      }
      if (_attributesChanged(insert.attributes, next)) {
        updates.add(insert.withAttributes(next));
      }
    }
    if (updates.isEmpty) {
      return CommandResult.failed(
        sawEditable ? 'Nothing changed.' : 'That block has no attributes.',
      );
    }
    final written = context.edit('Attedit', (transaction) {
      for (final insert in updates) {
        transaction.modify(insert);
      }
    });
    if (written == null) {
      return const CommandResult.failed(
        'The attributes were not changed; the objects may be on a locked layer.',
      );
    }
    return CommandResult(
      status: CommandStatus.ok,
      message:
          'Edited attributes on ${written.change.modified.length} insert(s).',
      transaction: written,
    );
  }
}

AttdefEntity? _definitionFor(List<AttdefEntity> defs, String tag) {
  final key = tag.toUpperCase();
  for (final def in defs) {
    if (def.tag.toUpperCase() == key) return def;
  }
  return null;
}

/// A typed JSON map must survive as-is, so read the raw value.
Map<String, String>? _stringMap(Object? raw) {
  if (raw is! Map) return null;
  return {
    for (final entry in raw.entries)
      if (entry.value != null) entry.key.toString(): entry.value.toString(),
  };
}

bool _attributesChanged(Map<String, String> before, Map<String, String> after) {
  if (before.length != after.length) return true;
  for (final entry in after.entries) {
    if (before[entry.key] != entry.value) return true;
  }
  return false;
}
