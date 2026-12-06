import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../models/command_runtime.dart';
import 'command_session.dart';
import 'input_state.dart';
import 'interactive_input.dart';
import 'selection_step.dart';

part 'command_runtime.g.dart';

/// The command sessions of every open drawing tab.
///
/// One drawing may wait for a point while another draws, so the runtime keeps
/// its state per [DocumentSession.id] instead of exposing one global "running
/// command". The workspace mirrors the active tab's session into its own state
/// for the UI, and closes a tab's session without touching its neighbours.
@Riverpod(keepAlive: true)
class CommandRuntime extends _$CommandRuntime implements CommandSessionOwner {
  final Map<String, CommandSession> _sessions = {};
  final Map<String, String> _lastCommands = {};
  CommandSessionHost? _host;
  int _nextInputId = 0;

  @override
  CommandRuntimeModel build() => const CommandRuntimeModel();

  /// Allocates the high-frequency prompt state for one command session.
  ///
  /// A prompt id is never reused, so a late keystroke from a finished command
  /// cannot write into the next prompt on the same tab.
  InputState newInputState(String tabId) {
    final id = '$tabId#${_nextInputId++}';
    return ref.read(inputStateProvider(id).notifier);
  }

  /// Connects the notifier to the workspace that provides command services.
  ///
  /// The host is the workspace itself, so passing it in avoids a provider cycle
  /// between the workspace and its command runtime.
  void bind(CommandSessionHost host) {
    _host = host;
  }

  CommandSessionHost get _boundHost {
    final host = _host;
    if (host == null) {
      throw StateError('CommandRuntime is not bound to a workspace.');
    }
    return host;
  }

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
      if (_lastCommands.remove(tabId) == null) return;
    } else {
      if (_lastCommands[tabId] == commandId) return;
      _lastCommands[tabId] = commandId;
    }
    _publish();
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
      host: _boundHost,
      descriptor: descriptor,
      session: session,
      tools: tools,
      inputState: newInputState(session.id),
      args: args,
      source: source,
    );
    _sessions[session.id] = command;
    _publish();
    try {
      final result = await command.run();
      if (result.isOk && descriptor.repeatable) {
        _lastCommands[session.id] = descriptor.id;
        _publish();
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
      host: _boundHost,
      descriptor: descriptor,
      session: session,
      tools: tools,
      inputState: input.inputState,
      args: args,
      source: source,
    )..input = input;
    _sessions[session.id] = command;
    _publish();
    return command;
  }

  /// Forgets [session] and releases the prompt it owns.
  ///
  /// A session superseded on the same tab still releases its own prompt here:
  /// the newer command has a different state object, so only the tab entry is
  /// shared.
  void end(CommandSession session) {
    final owned = identical(_sessions[session.tabId], session);
    if (owned) _sessions.remove(session.tabId);
    session.inputState.disposePrompt();
    if (owned) _publish();
  }

  /// Cancels the command waiting on [tabId] without cancelling its neighbours.
  void cancel(String tabId, [String reason = 'Cancelled']) {
    final session = _sessions.remove(tabId);
    if (session == null) return;
    session.cancel(reason);
    session.inputState.disposePrompt();
    _publish();
  }

  /// Drops everything belonging to a closed tab, including its repeat history.
  void removeTab(String tabId) {
    final session = _sessions.remove(tabId);
    final hadLast = _lastCommands.remove(tabId) != null;
    session?.cancel('Tab closed');
    session?.inputState.disposePrompt();
    if (session != null || hadLast) _publish();
  }

  void _publish() {
    state = CommandRuntimeModel(
      runningCommands: {
        for (final entry in _sessions.entries) entry.key: entry.value.commandId,
      },
      lastCommands: Map.unmodifiable(_lastCommands),
    );
  }
}
