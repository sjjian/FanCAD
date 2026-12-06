import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.toPolyline',
  title: 'Convert to Polyline',
  category: _category,
  description:
      'Turns selected lines into two-vertex polylines so they can be '
      'closed, opened or reversed as a chain.',
  aliases: ['convpline', 'topoly'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
  ],
);

class EditToPolylineCommand extends Command {
  const EditToPolylineCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return const CommandResult.cancelled();

    final lines = <LineEntity>[
      for (final id in ids)
        if (context.document.entity(id) case final LineEntity line) line,
    ];
    if (lines.isEmpty) {
      return const CommandResult.failed('Select at least one line to convert.');
    }

    final committed = context.edit('Convert to Polyline', (transaction) {
      for (final line in lines) {
        transaction
          ..add(
            PolylineEntity.fromPoints(
              id: 0,
              props: line.props,
              points: [line.start, line.end],
            ),
          )
          ..erase(line.id);
      }
    });
    if (committed == null) {
      return const CommandResult.failed(
        'Nothing was converted; the lines may be on a locked layer.',
      );
    }
    context.selection.replace(committed.change.added);
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Converted ${lines.length} line(s) to polylines.',
      data: {'ids': committed.change.added},
      transaction: committed,
    );
  }
}
