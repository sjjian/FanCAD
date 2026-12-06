import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'command_prompt_state.dart';
import 'command_run.dart';
import 'command_session.dart';
import 'command_state.dart';

export 'command_prompt_state.dart' show CommandPromptState;
export 'command_run.dart'
    show CommandRunHost, InteractionStarter, TabCommandRun;
export 'command_session.dart' show CommandInteractionPresenter, CommandSession;
export 'command_state.dart';

part 'command_runs.g.dart';

/// Caches one [TabCommandRun] per drawing tab and runs commands through it.
///
/// The workbench binds the registry, services and interaction presenter once;
/// screen widgets only ever see [CommandSession].
class CommandRuns {
  CommandRunHost? _host;

  final Map<String, TabCommandRun> _runs = {};

  /// Connects the runtime to the application host that supplies interaction
  /// presentation and command-line output.
  void bind({
    required CommandRegistry registry,
    required CommandServices services,
    CommandInteractionPresenter? presenter,
    InteractionStarter? interactionStarter,
    void Function(String message)? write,
  }) {
    _host = CommandRunHost(
      registry: registry,
      services: services,
      presenter: presenter,
      interactionStarter: interactionStarter,
      write: write,
    );
  }

  /// Replaces the interaction presenter without rebinding the runtime.
  void setPresenter(CommandInteractionPresenter presenter) {
    final host = _host;
    if (host == null) return;
    _host = host.copyWith(presenter: presenter);
  }

  CommandRunHost get _boundHost {
    final host = _host;
    if (host == null) {
      throw StateError('CommandRuns is not bound to a host.');
    }
    return host;
  }

  /// The run cached for [tabId], created on first use.
  TabCommandRun runFor(String tabId) {
    final existing = _runs[tabId];
    if (existing != null) return existing;
    final run = TabCommandRun(tabId: tabId, hostOf: () => _boundHost);
    _runs[tabId] = run;
    return run;
  }

  TabCommandRun? runIfAny(String tabId) => _runs[tabId];

  CommandPromptState? promptControlsFor(String tabId) =>
      runIfAny(tabId)?.promptControls;

  String? runningFor(String tabId) {
    final state = runIfAny(tabId)?.state;
    return state is CommandRunning ? state.commandId : null;
  }

  String? lastCommandFor(String tabId) => runIfAny(tabId)?.lastCommandId;

  void setLastCommand(String tabId, String? commandId) {
    runFor(tabId).setLastCommand(commandId);
  }

  int collectedPointCountFor(String tabId) =>
      runIfAny(tabId)?.collectedPointCount ?? 0;

  Future<CommandResult> run({
    required CommandDescriptor descriptor,
    required DocumentSession session,
    Map<String, Object?> args = const {},
    ChangeSource source = ChangeSource.user,
    void Function(String message)? log,
  }) => runFor(session.id).run(
    descriptor: descriptor,
    session: session,
    args: args,
    source: source,
    log: log,
  );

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
}

/// The shared command runtime for the current provider container.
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
  CommandState build(String tabId) {
    final runs = ref.watch(commandRunsProvider);
    final run = runs.runFor(tabId);
    final subscription = run.changes.listen((next) => state = next);
    ref.onDispose(subscription.cancel);
    return run.state;
  }
}
