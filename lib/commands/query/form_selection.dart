import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../command.dart';

const _category = 'Query';

const _spec = CommandSpec(
  id: 'query.formSelection',
  title: 'Select Objects',
  category: _category,
  description: 'Internal selection step for a form command.',
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Objects the form should operate on',
    ),
  ],
);

/// One selection prompt behind a dialog, so a form gets the same crosshair
/// step, count and Enter handling a command does.
class FormSelectionCommand extends Command {
  const FormSelectionCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return const CommandResult.cancelled();
    return CommandResult.ok(data: {'ids': ids});
  }
}
