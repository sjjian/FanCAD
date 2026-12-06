import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.array',
  title: 'Rectangular Array',
  category: _category,
  description: 'Creates a rectangular grid of copies of the selected objects.',
  aliases: ['ar', 'array'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
    InputDecl(
      kind: InputKind.integer,
      name: 'columns',
      description: 'Number of columns, including the original',
    ),
    InputDecl(
      kind: InputKind.integer,
      name: 'rows',
      description: 'Number of rows, including the original',
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'columnSpacing',
      description: 'Distance between columns along X',
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'rowSpacing',
      description: 'Distance between rows along Y',
    ),
  ],
);

class EditArrayCommand extends Command {
  const EditArrayCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return const CommandResult.cancelled();
    final columns = run.value<int>('columns') ?? 3;
    final rows = run.value<int>('rows') ?? 3;
    if (columns < 1 || rows < 1) {
      return const CommandResult.failed(
        'The array needs at least one row and one column.',
      );
    }
    final columnSpacing = run.value<double>('columnSpacing') ?? 0;
    final rowSpacing = run.value<double>('rowSpacing') ?? 0;
    final total = columns * rows - 1;
    if (total <= 0) {
      return const CommandResult.cancelled(
        'A one-by-one array is the original.',
      );
    }
    // A large array is easy to ask for by accident and expensive to undo by
    // hand, so a confirmation stands between the request and the drawing.
    if (total * ids.length > 5000) {
      final proceed = await context.ui.requestApproval(
        'Create a large array?',
        'This would add ${total * ids.length} objects to the drawing.',
      );
      if (!proceed) return const CommandResult.cancelled();
    }

    final committed = context.edit('Array', (transaction) {
      for (var row = 0; row < rows; row++) {
        for (var column = 0; column < columns; column++) {
          if (row == 0 && column == 0) continue;
          transaction.duplicate(
            ids,
            Mat3.translation(columnSpacing * column, rowSpacing * row),
          );
        }
      }
    });
    if (committed == null) {
      return const CommandResult.failed('Nothing was arrayed.');
    }
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Array: ${committed.change.added.length} copies created.',
      data: {'ids': committed.change.added},
      transaction: committed,
    );
  }
}
