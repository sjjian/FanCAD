import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'helpers.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.textContent',
  title: 'Edit Text',
  category: _category,
  description:
      'Changes the content of selected text, mtext, dimensions, '
      'attributes or leaders. On a dimension, empty restores the measured '
      'value and <> stands for that value, same as DIMEDIT.',
  aliases: ['ddedit', 'ted'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'text',
      required: false,
      description: 'New content, or dimension override',
    ),
  ],
);

class EditTextContentCommand extends Command {
  const EditTextContentCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return const CommandResult.cancelled();
    final targets = <CadEntity>[
      for (final id in ids)
        if (session.document.entity(id) case final CadEntity entity)
          if (isTextEditTarget(entity)) entity,
    ];
    if (targets.isEmpty) {
      return const CommandResult.failed(
        'Select text, mtext or a dimension to edit.',
      );
    }

    final hasText = run.has('text');
    final incoming = hasText
        ? (run.value<String>('text') ?? '')
        : textEditFieldValue(targets.first, document: session.document);
    final text = hasText
        ? incoming
        : textEditCommitValue(targets.first, incoming);
    if (targets.any(textEditRequiresContent) && text.isEmpty) {
      return const CommandResult.failed('Text cannot be empty.');
    }

    final field = hasText ? decodeDrawnText(text) : incoming;
    final committed = editCommand(session, run, 'Edit Text', (transaction) {
      for (final entity in targets) {
        if (textEditFieldValue(entity, document: session.document) != field) {
          final updated = entityWithEditedText(
            entity,
            textEditCommitValue(entity, field),
          );
          if (updated != null) transaction.modify(updated);
        }
        if (entity is DimensionEntity) {
          final label = editedDimensionBlockLabel(
            session.document,
            entity,
            field,
          );
          if (label != null) transaction.modify(label);
        }
      }
    });
    if (committed == null) {
      return const CommandResult.failed(
        'Nothing changed; the text is already that value, or the '
        'objects are on a locked layer.',
      );
    }
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Edited ${committed.change.modified.length} text object(s).',
      transaction: committed,
    );
  }
}
