import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'xref_helpers.dart';

const _category = 'Output';

const _spec = CommandSpec(
  id: 'xref.detach',
  title: 'Detach Xref',
  category: _category,
  description:
      'Removes an external reference and every insert that shows it. '
      'Omit the name to detach the selected xref, or the only xref in '
      'the drawing.',
  aliases: ['xrefdetach'],
  inputs: [
    InputDecl(
      kind: InputKind.text,
      name: 'name',
      required: false,
      description: 'Xref block to detach. Defaults to the selection.',
    ),
  ],
);

class XrefDetachCommand extends Command {
  const XrefDetachCommand(CommandHost host) : super(host: host);

  @override
  CommandSpec get spec => _spec;

  @override
  CommandRisk get risk => CommandRisk.destructive;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final targets = xrefsFromRun(run, session);
    if (targets.isEmpty) {
      return const CommandResult.failed('No xref was selected.');
    }

    final names = [for (final block in targets) block.name];
    final upper = {for (final name in names) name.toUpperCase()};
    final inserts = session.document.entities
        .whereType<InsertEntity>()
        .where((entity) => upper.contains(entity.blockName.toUpperCase()))
        .length;
    final proceed = await shell.requestApproval(
      names.length == 1
          ? 'Detach ${names.single}?'
          : 'Detach ${names.length} xrefs?',
      'This removes ${inserts == 1 ? '1 reference' : '$inserts references'} '
      'from the drawing.',
    );
    if (!proceed) return const CommandResult.cancelled();

    final committed = editCommand(session, run, 'Detach xref', (transaction) {
      for (final block in targets) {
        const XrefResolver().detach(
          host: session.document,
          name: block.name,
          transaction: transaction,
        );
      }
    });
    if (committed == null) {
      return const CommandResult.failed('The xref was not detached.');
    }
    session.selection.clear();
    shell.invalidate();
    return CommandResult(
      status: CommandStatus.ok,
      message: names.length == 1
          ? 'Detached ${names.single}.'
          : 'Detached ${names.length} xrefs.',
      data: {'blocks': names},
      transaction: committed,
    );
  }
}
