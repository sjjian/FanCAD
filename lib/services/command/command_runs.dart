import 'dart:async';

import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../models/command_session.dart';
import 'command_session.dart';

part 'command_runs.g.dart';

/// What the runtime needs from the application shell.
class CommandRunHost {
  const CommandRunHost({
    required this.registry,
    required this.services,
    this.write,
  });

  final CommandRegistry registry;
  final CommandServices services;
  final void Function(String message)? write;
}

/// Caches one [CommandSession] per drawing tab and runs commands through it.
///
/// The session owns values and the current input. The workbench only renders
/// that state; it never waits on a prompt or supplies a presenter.
class CommandRuns {
  CommandRunHost? _host;
  final Map<String, CommandSession> _sessions = {};
  final Map<String, String?> _lastCommand = {};
  final Map<String, StreamController<CommandSessionModel>> _views = {};
  final Map<String, StreamSubscription<CommandSessionModel>> _subscriptions = {};

  /// Connects the runtime to the application host.
  void bind({
    required CommandRegistry registry,
    required CommandServices services,
    void Function(String message)? write,
  }) {
    _host = CommandRunHost(
      registry: registry,
      services: services,
      write: write,
    );
  }

  CommandRunHost get _boundHost {
    final host = _host;
    if (host == null) throw StateError('CommandRuns is not bound to a host.');
    return host;
  }

  CommandSession? sessionIfAny(String tabId) => _sessions[tabId];

  CommandSessionModel stateFor(String tabId) =>
      _sessions[tabId]?.state ?? const CommandSessionModel();

  /// A replayed stream of the tab's session state.
  Stream<CommandSessionModel> statesFor(String tabId) {
    final controller = _views.putIfAbsent(
      tabId,
      () => StreamController<CommandSessionModel>.broadcast(sync: true),
    );
    final current = stateFor(tabId);
    return Stream<CommandSessionModel>.multi((emit) {
      emit.add(current);
      final subscription = controller.stream.listen(
        emit.add,
        onDone: emit.close,
        onError: emit.addError,
      );
      emit.onCancel = () { subscription.cancel(); };
    });
  }

  String? lastCommandFor(String tabId) => _lastCommand[tabId];

  void setLastCommand(String tabId, String? commandId) {
    _lastCommand[tabId] = commandId;
  }

  String? runningFor(String tabId) {
    final state = _sessions[tabId]?.state;
    if (state == null) return null;
    return switch (state.phase) {
      CommandSessionPhase.collecting ||
      CommandSessionPhase.executing => state.commandId,
      _ => null,
    };
  }

  /// Starts [definition] on [session] and returns its result when executed.
  Future<CommandResult> run({
    required CommandDefinition definition,
    required DocumentSession session,
    Map<String, Object?> args = const {},
    ChangeSource source = ChangeSource.user,
    void Function(String message)? log,
    bool interactive = true,
    bool handOff = false,
  }) {
    final host = _boundHost;
    final previous = _sessions[session.id];
    previous?.cancel('Superseded');
    final context = CommandContext(
      session: session,
      args: args,
      services: host.services,
      source: source,
      commandId: definition.id,
      isInteractive: interactive,
      canHandOff: interactive,
      log: log ?? host.write,
    );
    final commandSession = CommandSession(
      tabId: session.id,
      definition: definition,
      context: context,
      interactive: interactive,
      handOff: handOff,
      decorate: host.registry.decorateResult == null
          ? null
          : (result) => host.registry.decorateResult!(result, context),
    );
    _sessions[session.id] = commandSession;
    final view = _views.putIfAbsent(
      session.id,
      () => StreamController<CommandSessionModel>.broadcast(sync: true),
    );
    unawaited(_subscriptions.remove(session.id)?.cancel());
    _subscriptions[session.id] = commandSession.changes.listen((state) {
      if (!view.isClosed) view.add(state);
    });
    final result = commandSession.start(args: args).then((result) {
      if (result.isOk && definition.repeatable) {
        _lastCommand[session.id] = definition.id;
      }
      return result;
    });
    return result;
  }

  /// Drops everything belonging to a closed tab.
  void removeTab(String tabId) {
    _subscriptions.remove(tabId)?.cancel();
    _sessions.remove(tabId)?.dispose();
    _views.remove(tabId)?.close();
    _lastCommand.remove(tabId);
  }

  void dispose() {
    for (final subscription in _subscriptions.values) {
      subscription.cancel();
    }
    _subscriptions.clear();
    for (final session in _sessions.values) {
      session.dispose();
    }
    _sessions.clear();
    for (final view in _views.values) {
      view.close();
    }
    _views.clear();
    _lastCommand.clear();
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
    final subscription = runs.statesFor(tabId).listen((next) => state = next);
    ref.onDispose(subscription.cancel);
    return runs.stateFor(tabId);
  }
}
