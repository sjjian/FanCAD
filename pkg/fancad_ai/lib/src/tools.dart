import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_ops/fancad_ops.dart';

import 'provider.dart';
import 'session_exec.dart';

/// Drawing CLI. Commands are discovered through help/run.
LlmTool get fancadLlmTool => const LlmTool(
  name: fancadToolName,
  description: fancadToolDescription,
  parameters: fancadToolParameters,
);

/// Script CLI. Same action/path/args shape as [fancadLlmTool].
LlmTool get extensionsLlmTool => const LlmTool(
  name: extensionsToolName,
  description: extensionsToolDescription,
  parameters: extensionsToolParameters,
);

/// Resolves a `fancad` path back to a command.
CommandDefinition? commandForPath(CommandRegistry registry, String path) =>
    registry.find(path);

/// Approval label for the chat `exec` tool. Not registered as a command.
final CommandDefinition _execApproval = HandlerCommand(
  spec: const CommandSpec(
    id: execToolId,
    title: 'Exec',
    description: 'Evaluates one JavaScript snippet in the QuickJS sandbox.',
    inputs: [],
  ),
  risk: CommandRisk.destructive,
  handler: _execNotACommand,
);

Future<CommandResult> _execNotACommand(
  DocumentSession session,
  CommandParams run,
) async =>
    const CommandResult.failed('exec is not a drawing command');

/// The command a tool call will run.
///
/// The chat `exec` tool is approved as a destructive action, but it is not
/// looked up in [CommandRegistry]. The sandbox sits above that registry.
CommandDefinition? commandForCall(CommandRegistry registry, LlmToolCall call) {
  if (call.name == execToolId) return _execApproval;
  if (call.name != fancadToolName && call.name != extensionsToolName) {
    return null;
  }
  final path = '${call.arguments['path'] ?? ''}'.trim();
  if (path.isEmpty) return null;
  return commandForPath(registry, path);
}

/// Arguments that belong to the inner command, not the wrapper tool.
Map<String, Object?> runArgumentsOf(LlmToolCall call) {
  if (call.name == execToolId) {
    final source = call.arguments['source'];
    return source is String ? {'source': source} : const {};
  }
  if (call.name != fancadToolName && call.name != extensionsToolName) {
    return const {};
  }
  return asObjectMap(call.arguments['args']);
}
