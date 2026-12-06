import 'package:fancad_command/fancad_command.dart';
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
  const QuerySessionCommand(CommandHost host) : super(host: host);

  @override
  CommandSpec get spec => _spec;

  @override
  CommandRisk get risk => CommandRisk.readOnly;

  @override
  Future<CommandResult> execute(DocumentSession session, CommandParams run) async {
    final hosted = shell.describeSession(session);
    final data = hosted.isNotEmpty
        ? hosted
        : _fromSession(shell, session);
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
  CommandHost shell,
  DocumentSession session,
) {
  final path = shell.drawingPath(session)?.trim() ?? '';
  return {
    'drawingId': session.id,
    'title': shell.drawingTitle(session),
    if (path.isNotEmpty) 'path': path,
    'selectionCount': session.selection.ids.length,
    'viewport': null,
    'lastCreatedIds': const <int>[],
    'lastModifiedIds': const <int>[],
  };
}
