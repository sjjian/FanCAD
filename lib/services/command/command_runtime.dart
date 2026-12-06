import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';
import 'package:flutter/foundation.dart';

import 'command_session.dart';
import 'input_state.dart';
import 'interactive_input.dart';
import 'selection_step.dart';

/// The command sessions of every open drawing tab.
///
/// One drawing may wait for a point while another draws, so the runtime keeps
/// its state per [DocumentSession.id] instead of exposing one global "running
/// command". The workspace mirrors the active tab's session into its own state
/// for the UI, and closes a tab's session without touching its neighbours.
class CommandRuntime extends ChangeNotifier implements CommandSessionOwner {
  CommandRuntime(this.host);

  final CommandSessionHost host;

  final Map<String, CommandSession> _sessions = {};

  /// Last repeatable command per drawing tab, for empty-Enter repeat.
  final Map<String, String> _lastCommands = {};

  Iterable<CommandSession> get sessions => _sessions.values;

  @override
  CommandSession? sessionFor(String tabId) => _sessions[tabId];

  /// The prompt a tab is waiting on, or null when it is idle.
  InteractiveCommandInput? inputFor(String tabId) => _sessions[tabId]?.input;

  /// The object-selection step a tab is waiting on, or null.
  SelectionStep? selectionStepFor(String tabId) =>
      _sessions[tabId]?.input?.selectionStep;

  /// The command hub's live input state for a tab, or null when it is idle.
  InputState? inputStateFor(String tabId) =>
      _sessions[tabId]?.input?.inputState;

  /// The command a tab is running, or null when it is idle.
  String? runningFor(String tabId) => _sessions[tabId]?.commandId;

  /// The command an empty Enter repeats on [tabId], or null.
  String? lastCommandFor(String tabId) => _lastCommands[tabId];

  /// Restores the command an empty Enter repeats on [tabId].
  ///
  /// Internal steps such as the form selection helper run through the normal
  /// command path, so they would otherwise become the repeated command even
  /// though the user never typed them.
  void setLastCommand(String tabId, String? commandId) {
    if (commandId == null) {
      _lastCommands.remove(tabId);
    } else {
      _lastCommands[tabId] = commandId;
    }
  }

  /// Starts [descriptor] on [session], superseding that tab's previous command.
  ///
  /// Another drawing keeps its own prompt and tool. The caller is responsible
  /// for reporting the result to the person; the runtime only owns the session
  /// lifecycle.
  Future<CommandResult> run({
    required CommandDescriptor descriptor,
    required DocumentSession session,
    required ToolController tools,
    Map<String, Object?> args = const {},
    ChangeSource source = ChangeSource.user,
  }) async {
    final previous = _sessions[session.id];
    if (previous != null) {
      // Starting a new command cancels the old one on this tab only.
      previous.cancel('Superseded by ${descriptor.id}');
      tools.cancel();
    }
    final command = CommandSession(
      owner: this,
      host: host,
      descriptor: descriptor,
      session: session,
      tools: tools,
      args: args,
      source: source,
    );
    _sessions[session.id] = command;
    notifyListeners();
    try {
      final result = await command.run();
      if (result.isOk && descriptor.repeatable) {
        _lastCommands[session.id] = descriptor.id;
      }
      return result;
    } finally {
      end(command);
    }
  }

  /// Registers [input] as [session]'s prompt without running a command.
  ///
  /// This is the AI/MCP hand-off path: arguments answered what they could, and
  /// the missing value is now waiting for the crosshair. The runtime does not
  /// cancel an existing session here, matching the hand-off it replaced.
  CommandSession attach({
    required CommandDescriptor descriptor,
    required DocumentSession session,
    required ToolController tools,
    required InteractiveCommandInput input,
    Map<String, Object?> args = const {},
    ChangeSource source = ChangeSource.user,
  }) {
    final command = CommandSession(
      owner: this,
      host: host,
      descriptor: descriptor,
      session: session,
      tools: tools,
      args: args,
      source: source,
    )..input = input;
    _sessions[session.id] = command;
    notifyListeners();
    return command;
  }

  /// Forgets [session] when it still owns its tab.
  void end(CommandSession session) {
    if (!identical(_sessions[session.tabId], session)) return;
    _sessions.remove(session.tabId);
    notifyListeners();
  }

  /// Cancels the command waiting on [tabId] without cancelling its neighbours.
  void cancel(String tabId, [String reason = 'Cancelled']) {
    final session = _sessions.remove(tabId);
    if (session == null) return;
    session.cancel(reason);
    notifyListeners();
  }

  /// Drops everything belonging to a closed tab, including its repeat history.
  void removeTab(String tabId) {
    final session = _sessions.remove(tabId);
    final hadLast = _lastCommands.remove(tabId) != null;
    session?.cancel('Tab closed');
    if (session != null || hadLast) notifyListeners();
  }
}
