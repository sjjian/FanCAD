import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.overkill',
  title: 'Overkill',
  category: _category,
  description:
      'Deletes exact geometric duplicates and folds overlapping or abutting '
      'collinear lines into one stroke. The first copy is kept and '
      'stretched to the union. Omitted ids means the whole current space, '
      'so a leftover selection cannot hide the rest of the duplicates.',
  aliases: ['overkill'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      required: false,
      interactive: true,
      description: 'Objects to inspect; omitted uses the current space',
    ),
  ],
);

class EditOverkillCommand extends Command {
  const EditOverkillCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  CommandRisk get risk => CommandRisk.destructive;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final provided = run.value<List<int>>('ids');
    final ids = <int>[
      if (provided != null && provided.isNotEmpty)
        ...provided
      else
        for (final entity in session.document.activeEntities)
          if (session.document.isSelectable(entity)) entity.id,
    ];
    if (ids.isEmpty) return const CommandResult.cancelled();

    final plan = EditOperations.overkill([
      for (final id in ids) ?session.document.entity(id),
    ]);
    if (plan.isEmpty) {
      return const CommandResult.ok(message: 'No duplicate geometry.');
    }

    final committed = editCommand(session, run, 'Overkill', (transaction) {
      for (final entity in plan.replace) {
        transaction.modify(entity);
      }
      transaction.eraseAll(plan.erase);
    });
    if (committed == null) {
      return const CommandResult.failed(
        'Nothing was deleted; the duplicates may be on a locked layer.',
      );
    }
    session.selection.removeAll(committed.change.removed);
    final erased = committed.change.removed.length;
    final merged = plan.replace.length;
    return CommandResult(
      status: CommandStatus.ok,
      message: merged == 0
          ? 'Deleted $erased duplicate object(s).'
          : 'Merged $merged overlapping line(s); deleted $erased.',
      data: {
        'erased': committed.change.removed,
        'replaced': [for (final entity in plan.replace) entity.id],
      },
      transaction: committed,
    );
  }
}
