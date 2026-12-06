import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../command.dart';
import 'describe.dart';

const _category = 'Inquiry';

const _spec = CommandSpec(
  id: 'query.selection',
  title: 'Query Selection',
  category: _category,
  description:
      'Returns the current selection as structured records (id, kind, '
      'layer, bounds, short geometry). Use this instead of guessing ids. '
      'An empty selection is a successful empty list, not a prompt.',
  inputs: [],
);

class QuerySelectionCommand extends Command {
  const QuerySelectionCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  CommandRisk get risk => CommandRisk.readOnly;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final ids = context.selection.ids.toList();
    final records = <Map<String, Object?>>[];
    for (final id in ids.take(200)) {
      final entity = context.document.entity(id);
      if (entity == null) continue;
      records.add(describeEntity(context.document, entity));
    }
    return CommandResult(
      status: CommandStatus.ok,
      message: ids.isEmpty
          ? 'Nothing is selected.'
          : ids.length == 1
          ? '1 object selected.'
          : '${ids.length} objects selected.',
      data: {
        'count': ids.length,
        'returned': records.length,
        'entities': records,
      },
    );
  }
}
