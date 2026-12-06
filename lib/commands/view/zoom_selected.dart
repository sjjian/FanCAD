import 'package:fancad_command/fancad_command.dart';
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
  const ViewZoomSelectedCommand(CommandHost host) : super(host: host);

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final ids = session.selection.ids;
    if (ids.isEmpty) {
      return const CommandResult.failed('Nothing is selected.');
    }
    var box = const Bounds2.empty();
    for (final id in ids) {
      final entity = session.document.entity(id);
      if (entity != null) {
        box = box.union(session.document.boundsOfEntity(entity));
      }
    }
    if (box.isEmpty) {
      return const CommandResult.failed('The selection has no extent.');
    }
    shell.zoomTo(box);
    return const CommandResult.ok();
  }
}
