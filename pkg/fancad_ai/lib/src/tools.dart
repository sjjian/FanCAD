import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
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
CommandDescriptor? commandForPath(CommandRegistry registry, String path) =>
    registry.find(path);

/// Approval label for the chat `exec` tool. Not registered as a command.
final CommandDescriptor _execApproval = CommandDescriptor(
  spec: const CommandSpec(
    id: execToolId,
    title: 'Exec',
    description: 'Evaluates one JavaScript snippet in the QuickJS sandbox.',
    inputs: [],
  ),
  risk: CommandRisk.destructive,
  handler: _execNotACommand,
);

Future<CommandResult> _execNotACommand(CommandContext context) async =>
    const CommandResult.failed('exec is not a drawing command');

/// The command a tool call will run.
///
/// The chat `exec` tool is approved as a destructive action, but it is not
/// looked up in [CommandRegistry]. The sandbox sits above that registry.
CommandDescriptor? commandForCall(CommandRegistry registry, LlmToolCall call) {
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
