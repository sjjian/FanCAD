import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';

import '../command_line.dart';
import 'input_state.dart';
import 'interactive_input.dart';

/// The sessions a command can ask about, used to tell whether it still owns its
/// tab. Keeping this narrow lets [CommandSession] stay free of the runtime's
/// bookkeeping.
abstract class CommandSessionOwner {
  CommandSession? sessionFor(String tabId);
}

/// Workspace capabilities a command session needs while it runs.
///
/// The runtime deliberately knows nothing about tabs, dialogs or panels. It only
/// runs one command against the document it is handed and reports the result
/// back to the workspace.
abstract class CommandSessionHost {
  CommandRegistry get commandRegistry;
  CommandLineNotifier get commandLine;
  CommandServices get commandServices;
}

/// One command running on one drawing tab.
///
/// A session owns the [InteractiveCommandInput] it created, so releasing the
/// prompt after the command finishes is part of ending the session rather than
/// something each caller has to remember.
class CommandSession {
  CommandSession({
    required this.owner,
    required this.host,
    required this.descriptor,
    required this.session,
    required this.tools,
    required this.inputState,
    this.args = const {},
    this.source = ChangeSource.user,
  });

  final CommandSessionOwner owner;
  final CommandSessionHost host;
  final CommandDescriptor descriptor;
  final DocumentSession session;
  final ToolController tools;
  final InputState inputState;
  final Map<String, Object?> args;
  final ChangeSource source;

  /// The input the command is currently prompting through, once it has one.
  InteractiveCommandInput? input;

  String get tabId => session.id;
  String get commandId => descriptor.id;

  /// False once another session replaced this one on the same tab.
  bool get isCurrent => identical(owner.sessionFor(tabId), this);

  /// Runs the command and releases its prompt on the way out.
  ///
  /// A completed command keeps the selection it produced, such as the result of
  /// SELECT BYLAYER or a property change, so releasing it finishes the tool
  /// instead of cancelling it. A superseded session releases nothing: the newer
  /// session already owns the prompt and the tool stack.
  Future<CommandResult> run() async {
    CommandStatus? status;
    try {
      final result = await host.commandRegistry.run(
        descriptor.id,
        args: args,
        source: source,
        contextBuilder: (each) {
          final commandArgs = CommandArgs(args);
          final sessionInput = InteractiveCommandInput(
            sessionId: tabId,
            tools: tools,
            commandLine: host.commandLine,
            args: commandArgs,
            inputState: inputState,
            params: each.params,
          );
          input = sessionInput;
          return CommandContext(
            session: session,
            args: commandArgs,
            input: sessionInput,
            services: host.commandServices,
            source: source,
            commandId: each.id,
          );
        },
      );
      status = result.status;
      return result;
    } finally {
      if (isCurrent) {
        if (status == CommandStatus.ok) {
          input?.finish();
        } else {
          input?.cancel();
        }
      }
    }
  }

  /// Abandons the command, as Escape or a tab close does.
  void cancel([String reason = 'Cancelled']) {
    host.commandLine.cancelPendingFor(tabId, reason);
    input?.cancel();
  }
}
