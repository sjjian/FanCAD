import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../workspace.dart';

/// Where a command call came from.
enum CommandOrigin {
  /// A person typed it, clicked it, or pressed its chord.
  user,

  /// An AI turn, MCP request, script or test supplied the arguments.
  headless,

  /// One saved `extension.<name>` script.
  extension,
}

/// One request to run a command.
///
/// Every entry point builds this and calls `Workspace.invoke`. The planner owns
/// admission and target selection; the session owns values and execution.
class CommandCall {
  const CommandCall({
    required this.id,
    this.args = const {},
    this.origin = CommandOrigin.user,
    this.source = ChangeSource.user,
    this.tab,
    this.session,
    this.tabName,
    this.log,
  });

  final String id;
  final Map<String, Object?> args;
  final CommandOrigin origin;
  final ChangeSource source;

  /// Explicit tab for an interactive call.
  final DocumentTab? tab;

  /// Explicit drawing session for a headless call.
  final DocumentSession? session;

  /// Tab title used by callers that select a drawing by name.
  final String? tabName;

  final void Function(String message)? log;
}
