import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.changeColor',
  title: 'Change Colour',
  category: _category,
  description:
      'Sets the colour of the selected objects. Accepts an AutoCAD Color '
      'Index (1-255), a #rrggbb value, or ByLayer.',
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'color',
      description: 'ACI index, #rrggbb, ByLayer or ByBlock',
    ),
  ],
);

class EditChangeColorCommand extends Command {
  const EditChangeColorCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return const CommandResult.cancelled();
    final color = cadColorFromJson(run.value<String>('color') ?? '');
    final committed = editCommand(session, run, 'Change Colour', (transaction) {
      transaction.setColorOf(ids, color);
    });
    if (committed == null) {
      return const CommandResult.failed('Nothing changed.');
    }
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Recoloured ${committed.change.modified.length} object(s).',
      transaction: committed,
    );
  }
}
