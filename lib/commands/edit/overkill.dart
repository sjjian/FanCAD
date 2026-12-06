import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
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
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final provided = run.value<List<int>>('ids');
    final ids = <int>[
      if (provided != null && provided.isNotEmpty)
        ...provided
      else
        for (final entity in context.document.activeEntities)
          if (context.document.isSelectable(entity)) entity.id,
    ];
    if (ids.isEmpty) return const CommandResult.cancelled();

    final plan = EditOperations.overkill([
      for (final id in ids) ?context.document.entity(id),
    ]);
    if (plan.isEmpty) {
      return const CommandResult.ok(message: 'No duplicate geometry.');
    }

    final committed = context.edit('Overkill', (transaction) {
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
    context.selection.removeAll(committed.change.removed);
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
