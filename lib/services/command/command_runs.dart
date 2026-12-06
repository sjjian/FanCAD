import 'package:fancad_command/host.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'command_run.dart';
import 'command_prompt_state.dart';
import 'command_state.dart';

export 'command_run.dart' show CommandRun, CommandRunHost;
export 'command_prompt_state.dart' show CommandPromptState;
export 'command_state.dart';

part 'command_runs.g.dart';

/// Caches one [CommandRun] per drawing tab and runs commands through it.
///
/// This is the application runtime: the pure command protocol stays in
/// `fancad_command`, while the tab cache and the host binding live in services.
/// A host supplies the pieces that need Flutter, render state or a command
/// line: building the input, cancelling prompts and tearing down tools.
class CommandRuns implements CommandRunHost {
  CommandRunHost? _host;

  final Map<String, CommandRun> _runs = {};

  /// Connects the runtime to the application host that supplies input and
  /// tool teardown. Commands cannot run until this is called.
  void bind(CommandRunHost host) {
    _host = host;
  }

  CommandRunHost get _boundHost {
    final host = _host;
    if (host == null) {
      throw StateError('CommandRuns is not bound to a host.');
    }
    return host;
  }

  /// The run cached for [tabId], created on first use.
  CommandRun runFor(String tabId) {
    final existing = _runs[tabId];
    if (existing != null) return existing;
    final run = CommandRun(tabId: tabId, host: this);
    _runs[tabId] = run;
    return run;
  }

  /// The run for [tabId] when one was already created.
  CommandRun? runIfAny(String tabId) => _runs[tabId];

  /// The prompt controls a tab is using, if it is waiting on one.
  CommandPromptState? promptControlsFor(String tabId) =>
      runIfAny(tabId)?.promptControls;

  /// The input of the running command on [tabId], or null when it is idle.
  CommandInput? inputFor(String tabId) => runIfAny(tabId)?.input;

  /// The command a tab is running, or null when it is idle.
  String? runningFor(String tabId) {
    final state = runIfAny(tabId)?.state;
    return state is CommandRunning ? state.commandId : null;
  }

  /// The command an empty Enter repeats on [tabId], or null.
  String? lastCommandFor(String tabId) => runIfAny(tabId)?.lastCommandId;

  /// Restores the command an empty Enter repeats on [tabId].
  void setLastCommand(String tabId, String? commandId) {
    runFor(tabId).setLastCommand(commandId);
  }

  /// Starts [descriptor] on [session], superseding that tab's previous command.
  Future<CommandResult> run({
    required CommandDescriptor descriptor,
    required DocumentSession session,
    Map<String, Object?> args = const {},
    ChangeSource source = ChangeSource.user,
  }) => runFor(
    session.id,
  ).run(descriptor: descriptor, session: session, args: args, source: source);

  /// Registers [input] as [session]'s prompt without running a command.
  CommandRun attach({
    required CommandDescriptor descriptor,
    required DocumentSession session,
    required CommandInput input,
    ChangeSource source = ChangeSource.user,
  }) {
    final run = runFor(session.id);
    run.attach(descriptor: descriptor, input: input, source: source);
    return run;
  }

  /// Clears an attached session after its caller finished the command.
  void end(CommandRun run) => run.end();

  /// Cancels the command waiting on [tabId] without touching its neighbours.
  void cancel(String tabId) {
    runIfAny(tabId)?.cancel();
  }

  /// Drops everything belonging to a closed tab, including its repeat history.
  void removeTab(String tabId) {
    _runs.remove(tabId)?.dispose();
  }

  /// Releases every cached run.
  void dispose() {
    for (final run in _runs.values) {
      run.dispose();
    }
    _runs.clear();
    _host = null;
  }

  @override
  CommandRegistry get commandRegistry => _boundHost.commandRegistry;

  @override
  CommandServices get commandServices => _boundHost.commandServices;

  @override
  CommandInput createInput({
    required CommandRun run,
    required CommandDescriptor descriptor,
    required DocumentSession session,
    required CommandArgs args,
    required List<CommandParam> params,
  }) => _boundHost.createInput(
    run: run,
    descriptor: descriptor,
    session: session,
    args: args,
    params: params,
  );
}

/// The shared command runtime for the current provider container.
///
/// The workbench binds it to `CommandInteractionHost` so the runtime can build
/// interactive input and tear down tools.
@Riverpod(keepAlive: true)
CommandRuns commandRuns(Ref ref) {
  final runs = CommandRuns();
  ref.onDispose(runs.dispose);
  return runs;
}

/// The command state the UI renders for one drawing tab.
///
/// This is a thin projection of the cached [CommandRun]. It exists so
/// widgets can watch a state slice instead of reaching into the runtime and
/// listening to internal prompt objects.
@Riverpod()
class CommandView extends _$CommandView {
  @override
  CommandState build(String tabId) {
    final runs = ref.watch(commandRunsProvider);
    final run = runs.runFor(tabId);
    final subscription = run.changes.listen((next) => state = next);
    ref.onDispose(subscription.cancel);
    return run.state;
  }
}
