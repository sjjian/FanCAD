import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.changeLineweight',
  title: 'Change Lineweight',
  category: _category,
  description:
      'Sets the lineweight of the selected objects. Accepts a millimetre '
      'value (0.25), hundredths (25), ByLayer, ByBlock, Default or '
      'hairline.',
  aliases: ['lw', 'lweight', 'lineweight'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'weight',
      description: 'Millimetres, hundredths, ByLayer, ByBlock or hairline',
    ),
  ],
);

class EditChangeLineweightCommand extends Command {
  const EditChangeLineweightCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return const CommandResult.cancelled();
    final raw = run.value<String>('weight') ?? '';
    final weight = LineWeight.tryParse(raw);
    if (weight == null) {
      return CommandResult.failed(
        '"$raw" is not a lineweight. Use 0.25, 25, ByLayer, ByBlock, '
        'Default or hairline.',
      );
    }

    final committed = context.edit('Change Lineweight', (transaction) {
      transaction.setLineWeightOf(ids, weight);
    });
    if (committed == null) {
      return const CommandResult.failed('Nothing changed.');
    }
    return CommandResult(
      status: CommandStatus.ok,
      message:
          'Set lineweight on ${committed.change.modified.length} object(s).',
      transaction: committed,
    );
  }
}
