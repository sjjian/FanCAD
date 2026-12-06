import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.dimensionText',
  title: 'Dimension Text',
  category: _category,
  description:
      'Overrides the text of selected dimensions. Empty restores the '
      'measured value; <> stands for that value; a single space hides '
      'the text.',
  aliases: ['dimedit', 'dimtext'],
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
      description: 'Override text, empty for measured, space to hide',
    ),
  ],
);

class EditDimensionTextCommand extends Command {
  const EditDimensionTextCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return const CommandResult.cancelled();
    final targets = <DimensionEntity>[
      for (final id in ids)
        if (context.document.entity(id) case final DimensionEntity dim) dim,
    ];
    if (targets.isEmpty) {
      return const CommandResult.failed('Select at least one dimension.');
    }

    final text = run.has('text')
        ? (run.value<String>('text') ?? '')
        : targets.first.overrideText;

    final committed = context.edit('Dimension Text', (transaction) {
      for (final dim in targets) {
        if (dim.overrideText == text) continue;
        transaction.modify(
          DimensionEntity(
            id: dim.id,
            props: dim.props,
            definitionPoints: dim.definitionPoints,
            textPosition: dim.textPosition,
            measurement: dim.measurement,
            overrideText: text,
            styleName: dim.styleName,
            dimensionType: dim.dimensionType,
          ),
        );
      }
    });
    if (committed == null) {
      return const CommandResult.failed(
        'Nothing changed; the text is already that value, or the '
        'dimensions are on a locked layer.',
      );
    }
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Set text on ${committed.change.modified.length} dimension(s).',
      transaction: committed,
    );
  }
}
