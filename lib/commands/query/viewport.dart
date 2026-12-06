import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _category = 'Inquiry';

const _spec = CommandSpec(
  id: 'query.viewport',
  title: 'Query Viewport',
  category: _category,
  description:
      'Returns the active camera: centre, scale and visible window as '
      '[minX, minY, maxX, maxY]. Pass that window to query.entities to '
      'list what the user is looking at.',
  inputs: [],
);

class QueryViewportCommand extends Command {
  const QueryViewportCommand(CommandHost host) : super(host: host);

  @override
  CommandSpec get spec => _spec;

  @override
  CommandRisk get risk => CommandRisk.readOnly;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final view = shell.describeView();
    if (view.isEmpty) {
      return const CommandResult.failed('No view is open.');
    }
    final visible = view['visible'];
    final center = view['center'];
    final scale = view['scale'];
    final message = visible is List && visible.length >= 4
        ? 'Visible [${_num(visible[0])}, ${_num(visible[1])}, '
              '${_num(visible[2])}, ${_num(visible[3])}], '
              'scale ${_num(scale)}.'
        : center is List && center.length >= 2
        ? 'Viewport centre (${_num(center[0])}, ${_num(center[1])}), '
              'scale ${_num(scale)}; size is not known yet.'
        : 'Viewport reported.';
    return CommandResult(
      status: CommandStatus.ok,
      message: message,
      data: view,
    );
  }
}

String _num(Object? value) {
  if (value is num) return value.toStringAsFixed(2);
  return '$value';
}
