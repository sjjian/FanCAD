import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _category = 'Inquiry';

const _spec = CommandSpec(
  id: 'query.session',
  title: 'Session',
  category: _category,
  description:
      'Returns compact statistics for the live session: which drawing is '
      'targeted, how many objects are selected, the visible window, snap, '
      'and any command already running. Call query.summary for entity counts '
      'and query.selection when you need the picked objects.',
  aliases: ['session'],
  inputs: [],
);

class QuerySessionCommand extends Command {
  const QuerySessionCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  CommandRisk get risk => CommandRisk.readOnly;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final hosted = context.drawing.describeSession(context.session);
    final data = hosted.isNotEmpty
        ? hosted
        : _fromSession(context.drawing, context.session);
    final count = data['selectionCount'];
    final n = count is int ? count : 0;
    final running = data['runningCommand'];
    final command = running is String && running.isNotEmpty ? running : 'none';
    final picked = n == 0 ? 'Nothing selected' : '$n selected';
    return CommandResult(
      status: CommandStatus.ok,
      message: '$picked. Running command: $command.',
      data: data,
    );
  }
}

Map<String, Object?> _fromSession(
  CommandDrawingPort drawing,
  DocumentSession session,
) {
  final path = drawing.drawingPath(session)?.trim() ?? '';
  return {
    'drawingId': session.id,
    'title': drawing.drawingTitle(session),
    if (path.isNotEmpty) 'path': path,
    'selectionCount': session.selection.ids.length,
    'viewport': null,
    'lastCreatedIds': const <int>[],
    'lastModifiedIds': const <int>[],
  };
}
