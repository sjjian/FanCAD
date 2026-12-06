import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _view = 'View';

const _spec = CommandSpec(
  id: 'view.zoomSelected',
  title: 'Zoom to Selection',
  category: _view,
  description: 'Fits the selected objects in the window.',
  aliases: ['zs'],
  inputs: [],
);

class ViewZoomSelectedCommand extends Command {
  const ViewZoomSelectedCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final ids = context.selection.ids;
    if (ids.isEmpty) {
      return const CommandResult.failed('Nothing is selected.');
    }
    var box = const Bounds2.empty();
    for (final id in ids) {
      final entity = context.document.entity(id);
      if (entity != null) {
        box = box.union(context.document.boundsOfEntity(entity));
      }
    }
    if (box.isEmpty) {
      return const CommandResult.failed('The selection has no extent.');
    }
    context.view.zoomTo(box);
    return const CommandResult.ok();
  }
}
