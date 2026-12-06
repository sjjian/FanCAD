import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command_base.dart';

const _category = 'Modify';

class EditChangeLineweightCommand extends FanCadCommand {
  const EditChangeLineweightCommand();

  @override
  String get id => 'edit.changeLineweight';
  @override
  String get title => 'Change Lineweight';
  @override
  String get category => _category;
  @override
  List<String> get aliases => const ['lw', 'lweight', 'lineweight'];
  @override
  String get description =>
      'Sets the lineweight of the selected objects. Accepts a millimetre '
      'value (0.25), hundredths (25), ByLayer, ByBlock, Default or '
      'hairline.';
  @override
  List<CommandParam> get params => const [
    SelectionInputSpec(name: 'ids', description: 'Entities to operate on'),
    TextInputSpec(
      name: 'weight',
      description: 'Millimetres, hundredths, ByLayer, ByBlock or hairline',
    ),
  ];

  @override
  Future<CommandResult> run(CommandContext context) async {
    final ids = await context.resolveSelection(
      'ids',
      context.commandPrompt(context.l10n.prompt_select_objects),
    );
    if (ids.isEmpty) return const CommandResult.cancelled();
    final raw = await context.resolveText(
      'weight',
      context.commandPrompt(context.l10n.prompt_enter_lineweight),
    );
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
