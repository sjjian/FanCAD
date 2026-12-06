import 'package:fancad_command/fancad_command.dart';

import '../command_host.dart';

import 'reset.dart';
import 'session.dart';

/// Renderer diagnostics, kept apart from the drawing commands.
///
/// These commands answer "how expensive was the last frame", not "what is in
/// the drawing". They are not hidden: `isPerfCliCommand` routes them to the
/// `perf` catalog, and the assistant is only handed the `fancad` and
/// `extensions` tools, so operators reach them through the MCP `perf` tool.
class PerfCommands {
  const PerfCommands._();

  static List<CommandDefinition> all(CommandHost host) => [
    PerfSessionCommand(host),
    PerfResetCommand(host),
  ];
}
