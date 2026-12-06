import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.justifyText',
  title: 'Justify Text',
  category: _category,
  description:
      'Changes the justification of selected text or mtext and moves the '
      'insertion point so the letters stay where they are. Align and Fit '
      'are not offered; they need a second point.',
  aliases: ['justifytext', 'justify'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'justify',
      description: 'Left, Center, Right, TL, TC, TR, ML, MC, MR, BL, BC, BR',
    ),
  ],
);

class EditJustifyTextCommand extends Command {
  const EditJustifyTextCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return const CommandResult.cancelled();
    final targets = <CadEntity>[
      for (final id in ids)
        if (context.document.entity(id) case final CadEntity entity)
          if (entity is TextEntity || entity is MTextEntity) entity,
    ];
    if (targets.isEmpty) {
      return const CommandResult.failed('Select text or mtext to justify.');
    }
    final justify = (run.value<String>('justify') ?? '').trim();
    if (justify.isEmpty) {
      return const CommandResult.failed('JUSTIFYTEXT needs a justification.');
    }
    final key = justify.toLowerCase().replaceAll(RegExp(r'[\s_-]+'), '');
    if (const {'a', 'align', 'aligned', 'f', 'fit'}.contains(key)) {
      return const CommandResult.failed(
        'Align and Fit need two points. Use Left, Center, Right or a '
        'corner code such as TL.',
      );
    }
    if (EditOperations.parseTextJustify(
          justify,
          currentH: TextHAlign.left,
          currentV: TextVAlign.baseline,
        ) ==
        null) {
      return CommandResult.failed(
        '"$justify" is not a justification. Use Left, Center, Right, '
        'TL, TC, TR, ML, MC, MR, BL, BC or BR.',
      );
    }
    final committed = context.edit('Justify Text', (transaction) {
      for (final entity in targets) {
        final updated = switch (entity) {
          TextEntity() => EditOperations.justifyText(entity, justify),
          MTextEntity() => EditOperations.justifyMText(entity, justify),
          _ => null,
        };
        if (updated == null || updated == entity) continue;
        transaction.modify(updated);
      }
    });
    if (committed == null) {
      return const CommandResult.failed(
        'Nothing changed; the text already has that justification, or '
        'the objects are on a locked layer.',
      );
    }
    return CommandResult(
      status: CommandStatus.ok,
      message:
          'Changed justification on ${committed.change.modified.length} '
          'text object(s).',
      transaction: committed,
    );
  }
}
