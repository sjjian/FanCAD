import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.reverse',
  title: 'Reverse',
  category: _category,
  description:
      'Reverses the direction of selected lines and polylines. The drawn '
      'shape stays the same; start and end swap, which matters for linetypes '
      'and for commands that follow a chain.',
  aliases: ['reverse', 'rev'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
  ],
);

class EditReverseCommand extends Command {
  const EditReverseCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return const CommandResult.cancelled();

    final reversed = <CadEntity>[];
    for (final id in ids) {
      final entity = session.document.entity(id);
      if (entity == null) continue;
      final next = EditOperations.reverse(entity);
      if (next != null) reversed.add(next);
    }
    if (reversed.isEmpty) {
      return const CommandResult.failed(
        'Reverse currently supports lines and polylines.',
      );
    }

    final committed = editCommand(session, run, 'Reverse', (transaction) {
      for (final entity in reversed) {
        transaction.modify(entity);
      }
    });
    if (committed == null) {
      return const CommandResult.failed(
        'Nothing was reversed; the objects may be on a locked layer.',
      );
    }
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Reversed ${reversed.length} object(s).',
      transaction: committed,
    );
  }
}
