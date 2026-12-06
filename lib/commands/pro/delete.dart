import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../command.dart';
import 'layout_helpers.dart';

const _category = 'Output';

const _spec = CommandSpec(
  id: 'layout.delete',
  title: 'Delete Layout',
  category: _category,
  description:
      'Removes a paper-space layout tab and the entities on that sheet. '
      'Model cannot be deleted. Omit the name to delete the current tab.',
  aliases: ['layoutremove'],
  inputs: [
    InputDecl(
      kind: InputKind.text,
      name: 'name',
      required: false,
      description: 'Tab to delete. Defaults to the current paper layout.',
    ),
  ],
);

class LayoutDeleteCommand extends Command {
  const LayoutDeleteCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  CommandRisk get risk => CommandRisk.destructive;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    var requested = run.value<String>('name')?.trim() ?? '';
    if (requested.isEmpty) {
      if (!context.document.activeLayout.isModelSpace) {
        requested = context.document.activeLayoutName;
      } else {
        return const CommandResult.failed('No layout was chosen.');
      }
    }
    final layout = layoutNamed(context.document, requested);
    if (layout == null) {
      return CommandResult.failed('No layout named $requested');
    }
    if (layout.isModelSpace) {
      return const CommandResult.failed('Model cannot be deleted.');
    }

    final paperIds = [
      for (final entity in context.document.entitiesOf(layout.blockName))
        entity.id,
    ];
    final sharedBlock =
        context.document.layouts
            .where((item) => item.blockName == layout.blockName)
            .length >
        1;
    final wasActive = context.document.activeLayoutName == layout.name;
    final modelName = context.document.layouts
        .firstWhere((item) => item.isModelSpace)
        .name;

    final proceed = await context.ui.requestApproval(
      'Delete layout "${layout.name}"?',
      sharedBlock
          ? 'This removes the layout tab. Its paper block is shared with '
                'another layout, so those objects stay.'
          : 'This also deletes ${paperIds.length} paper-space object(s).',
    );
    if (!proceed) return const CommandResult.cancelled();

    final committed = context.edit('Delete Layout', (transaction) {
      if (!sharedBlock) {
        for (final id in paperIds) {
          transaction.erase(id);
        }
      }
      if (wasActive) transaction.setActiveLayout(modelName);
      transaction.removeLayout(layout.name);
    });
    if (committed == null) {
      return const CommandResult.failed('The layout was not deleted.');
    }
    context.view.invalidate();
    context.view.zoomTo(null);
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Layout "${layout.name}" deleted.',
      data: {'name': layout.name, 'erased': sharedBlock ? 0 : paperIds.length},
      transaction: committed,
    );
  }
}
