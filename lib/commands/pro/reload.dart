import 'dart:io';

import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'xref_helpers.dart';

const _category = 'Output';

const _spec = CommandSpec(
  id: 'xref.reload',
  title: 'Reload Xref',
  category: _category,
  description:
      'Re-reads attached external references from their stored paths. '
      'Omit the name to reload the selected xref, or the only xref in '
      'the drawing.',
  aliases: ['xrefreload'],
  inputs: [
    InputDecl(
      kind: InputKind.text,
      name: 'name',
      required: false,
      description: 'Xref block to reload. Defaults to the selection.',
    ),
  ],
);

class XrefReloadCommand extends Command {
  const XrefReloadCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final targets = xrefsFromRun(run, context);
    if (targets.isEmpty) {
      return const CommandResult.failed('No xref was selected.');
    }

    final loaded = <({BlockRecord block, DrawingData foreign})>[];
    for (final block in targets) {
      final path = block.xrefPath;
      if (path.isEmpty || !File(path).existsSync()) {
        return CommandResult.failed(
          'Cannot find the file for "${block.name}".',
        );
      }
      try {
        final imported = await context.drawing.drawingFiles.open(path);
        loaded.add((block: block, foreign: imported.document));
      } on Object catch (error) {
        return CommandResult.failed('Could not reload "${block.name}": $error');
      }
    }

    final committed = context.edit('Reload xref', (transaction) {
      for (final item in loaded) {
        const XrefResolver().attach(
          host: context.document,
          foreign: item.foreign,
          path: item.block.xrefPath,
          blockName: item.block.name,
          transaction: transaction,
        );
      }
    });
    if (committed == null) {
      return const CommandResult.failed('The xref was not reloaded.');
    }
    context.view.invalidate();
    final names = [for (final item in loaded) item.block.name];
    return CommandResult(
      status: CommandStatus.ok,
      message: names.length == 1
          ? 'Reloaded ${names.single}.'
          : 'Reloaded ${names.length} xrefs.',
      data: {
        'blocks': names,
        'entities': [for (final item in loaded) item.foreign.entityCount],
      },
      transaction: committed,
    );
  }
}
