import 'dart:async';

import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../commands/command_host.dart';
import '../../models/command_session.dart';
import 'command_session.dart';

part 'command_runs.g.dart';

/// What the session needs from the application shell.
class CommandRunHost {
  const CommandRunHost({
    required this.registry,
    required this.host,
    this.write,
  });

  final CommandRegistry registry;
  final CommandHost host;
  final void Function(String message)? write;
}

/// The current command session for each drawing tab.
///
/// This is a plain map plus a revision counter. The screen watches the
/// counter through [CommandView]; there is no runner, subscription tree or
/// per-tab stream.
class CommandRuns {
  CommandRunHost? _host;
  final Map<String, CommandSession> _sessions = {};
  final Map<String, String?> _lastCommand = {};

  /// Bumped whenever any tab's snapshot changes.
  final ValueNotifier<int> revision = ValueNotifier<int>(0);

  void bind({
    required CommandRegistry registry,
    required CommandHost host,
    void Function(String message)? write,
  }) {
    _host = CommandRunHost(registry: registry, host: host, write: write);
  }

  void _notify() => revision.value++;

  CommandSession? sessionIfAny(String tabId) => _sessions[tabId];

  CommandSessionModel stateFor(String tabId) =>
      _sessions[tabId]?.state ?? const CommandSessionModel();

  String? lastCommandFor(String tabId) => _lastCommand[tabId];

  void setLastCommand(String tabId, String? commandId) {
    _lastCommand[tabId] = commandId;
  }

  String? runningFor(String tabId) {
    final session = _sessions[tabId];
    if (session == null || session.current == null) return null;
    return session.definition.id;
  }

  /// Starts [definition] on [session] and returns its result when it executes.
  Future<CommandResult> run({
    required CommandDefinition definition,
    required DocumentSession session,
    Map<String, Object?> args = const {},
    ChangeSource source = ChangeSource.user,
  }) {
    final previous = _sessions[session.id];
    previous?.cancel('Superseded');
    final commandSession = CommandSession(
      tabId: session.id,
      definition: definition,
      session: session,
      source: source,
      onChanged: (_) => _notify(),
    );
    _sessions[session.id] = commandSession;
    _notify();
    return commandSession.start(args: args).then((result) {
      if (result.isOk && definition.repeatable) {
        _lastCommand[session.id] = definition.id;
      }
      return result;
    });
  }

  void removeTab(String tabId) {
    _sessions.remove(tabId)?.dispose();
    _lastCommand.remove(tabId);
    _notify();
  }

  void dispose() {
    for (final session in _sessions.values) {
      session.dispose();
    }
    _sessions.clear();
    _lastCommand.clear();
    revision.dispose();
    _host = null;
  }
}

@Riverpod(keepAlive: true)
CommandRuns commandRuns(Ref ref) {
  final runs = CommandRuns();
  ref.onDispose(runs.dispose);
  return runs;
}

/// The command state the UI renders for one drawing tab.
@Riverpod()
class CommandView extends _$CommandView {
  @override
  CommandSessionModel build(String tabId) {
    final runs = ref.watch(commandRunsProvider);
    void listener() => state = runs.stateFor(tabId);
    runs.revision.addListener(listener);
    ref.onDispose(() => runs.revision.removeListener(listener));
    return runs.stateFor(tabId);
  }
}
