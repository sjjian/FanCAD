import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'xref_helpers.dart';

const _category = 'Output';

const _spec = CommandSpec(
  id: 'xref.bind',
  title: 'Bind Xref',
  category: _category,
  description:
      'Turns an external reference into a local block so the drawing '
      'no longer depends on that file. Inserts stay where they are. '
      'Omit the name to bind the selected xref, or the only xref in '
      'the drawing.',
  aliases: ['xrefbind'],
  inputs: [
    InputDecl(
      kind: InputKind.text,
      name: 'name',
      required: false,
      description: 'Xref block to bind. Defaults to the selection.',
    ),
  ],
);

class XrefBindCommand extends Command {
  const XrefBindCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final targets = xrefsFromRun(run, context);
    if (targets.isEmpty) {
      return const CommandResult.failed('No xref was selected.');
    }

    final names = [for (final block in targets) block.name];
    final committed = context.edit('Bind xref', (transaction) {
      for (final block in targets) {
        const XrefResolver().bind(
          host: context.document,
          name: block.name,
          transaction: transaction,
        );
      }
    });
    if (committed == null) {
      return const CommandResult.failed('The xref was not bound.');
    }
    context.view.invalidate();
    return CommandResult(
      status: CommandStatus.ok,
      message: names.length == 1
          ? 'Bound ${names.single}.'
          : 'Bound ${names.length} xrefs.',
      data: {'blocks': names},
      transaction: committed,
    );
  }
}
