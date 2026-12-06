import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'commands.dart';

const _category = 'File';

const _spec = CommandSpec(
  id: 'file.list',
  title: 'List Drawings',
  category: _category,
  description:
      'Lists every open drawing tab: id, title, path, dirty, whether it is '
      'active, entity count, and the current layout. Use the id as the '
      'fancad tab selector to operate on a drawing without switching the UI.',
  inputs: [],
);

class FileListCommand extends Command {
  const FileListCommand(this.files);

  @override
  CommandSpec get spec => _spec;

  final FileCommands files;

  @override
  bool get requiresDrawing => false;
  @override
  CommandRisk get risk => CommandRisk.readOnly;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final sessions = files.listSessions?.call() ?? const <DocumentSession>[];
    final activeId = files.activeSessionId?.call();
    return CommandResult.ok(
      message: '${sessions.length} open drawing(s).',
      data: {
        'drawings': [
          for (final session in sessions)
            {
              'id': session.id,
              'title': context.drawing.drawingTitle(session),
              'path': context.drawing.drawingPath(session),
              'dirty': context.drawing.drawingIsDirty(session),
              'active': session.id == activeId,
              'entityCount': session.document.entityCount,
              'activeLayout': session.document.activeLayoutName,
            },
        ],
      },
    );
  }
}
