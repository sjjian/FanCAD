import 'dart:async';

import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../screen/widgets/interaction/selection_step.dart';
import 'command_prompt_state.dart';
import 'command_session.dart';
import 'command_state.dart';

/// Builds the state-machine interaction for a step, or null when the step
/// still belongs to the legacy presenter.
typedef InteractionStarter =
    Future<CommandStep>? Function({
      required String tabId,
      required String commandId,
      required CommandSpec spec,
      required CommandRun values,
      required InputDecl step,
      required DocumentSession session,
    });

/// What a tab run needs from the application shell.
///
/// The registry and services come from the workspace; the presenter is the
/// workbench's way of putting a command's interaction widget on screen.
class CommandRunHost {
  const CommandRunHost({
    required this.registry,
    required this.services,
    this.presenter,
    this.interactionStarter,
    this.write,
  });

  final CommandRegistry registry;
  final CommandServices services;
  final CommandInteractionPresenter? presenter;
  final InteractionStarter? interactionStarter;
  final void Function(String message)? write;

  CommandRunHost copyWith({
    CommandInteractionPresenter? presenter,
    InteractionStarter? interactionStarter,
    void Function(String message)? write,
  }) => CommandRunHost(
    registry: registry,
    services: services,
    presenter: presenter ?? this.presenter,
    interactionStarter: interactionStarter ?? this.interactionStarter,
    write: write ?? this.write,
  );
}

/// Drives one drawing tab's command session and publishes its state.
///
/// The run is the single management point for a tab: it starts and supersedes
/// commands, owns the last repeatable command, and folds prompt, input and
/// selection reports into one [CommandState].
class TabCommandRun {
  TabCommandRun({
    required this.tabId,
    required CommandRunHost Function() hostOf,
  }) : _hostOf = hostOf;

  /// Drawing tab this run belongs to.
  final String tabId;

  final CommandRunHost Function() _hostOf;

  CommandRunHost get host => _hostOf();

  final StreamController<CommandState> _changes =
      StreamController<CommandState>.broadcast(sync: true);

  CommandState _state = const CommandState.idle();

  /// Incremented whenever a new session supersedes the previous one.
  int _generation = 0;

  CommandPromptState? _prompt;
  _PendingSession? _pending;
  String? _lastCommandId;
  bool _disposed = false;

  /// Last point the current interaction has picked.
  Vec2? lastPick;

  /// Vertices the current interaction has collected.
  int collectedPointCount = 0;

  /// The object-selection step currently waiting, if any.
  SelectionStep? selectionStep;

  CommandState get state => _state;

  Stream<CommandState> get changes async* {
    yield _state;
    yield* _changes.stream;
  }

  /// The live field state this tab renders while a widget waits on a value.
  CommandPromptState get promptState {
    final existing = _prompt;
    if (existing != null) return existing;
    final prompt = CommandPromptState();
    _prompt = prompt;
    return prompt;
  }

  CommandPromptState? get promptControls => _prompt;

  String? get lastCommandId => _lastCommandId;

  /// Runs [descriptor] on this tab, superseding whatever was waiting.
  Future<CommandResult> run({
    required CommandDescriptor descriptor,
    required DocumentSession session,
    Map<String, Object?> args = const {},
    ChangeSource source = ChangeSource.user,
    void Function(String message)? log,
  }) async {
    _checkNotDisposed();
    final generation = ++_generation;
    _clearPrompt();
    _pending?.cancel();
    _pending = null;
    _emit(CommandState.running(commandId: descriptor.id));

    final interactive = source == ChangeSource.user;
    final canHandOff = source == ChangeSource.ai;
    final collectStep = interactive || canHandOff
        ? (CommandRun values, InputDecl decl) => _collectStep(
            descriptor.id,
            descriptor.spec,
            values,
            decl,
            session,
          )
        : null;

    CommandResult? result;
    try {
      result = await host.registry.run(
        descriptor.id,
        args: args,
        source: source,
        contextBuilder: (each) => CommandContext(
          session: session,
          args: args,
          services: host.services,
          source: source,
          commandId: each.id,
          collectStep: collectStep,
          isInteractive: interactive,
          canHandOff: canHandOff,
          log: log ?? host.write,
        ),
      );
      if (result.isOk && descriptor.repeatable) {
        _lastCommandId = descriptor.id;
      }
      return result;
    } finally {
      if (generation == _generation) {
        _pending = null;
        collectedPointCount = 0;
        selectionStep = null;
        _clearPrompt();
        _emit(const CommandState.idle());
      }
    }
  }

  Future<CommandStep?> _collectStep(
    String commandId,
    CommandSpec spec,
    CommandRun values,
    InputDecl decl,
    DocumentSession session,
  ) {
    final starter = host.interactionStarter;
    if (starter != null) {
      final started = starter(
        tabId: tabId,
        commandId: commandId,
        spec: spec,
        values: values,
        step: decl,
        session: session,
      );
      if (started != null) return started;
    }
    final presenter = host.presenter;
    if (presenter == null) return Future.value(const CommandStep.cancel());
    final pending = _PendingSession(
      tabId: tabId,
      commandId: commandId,
      spec: spec,
      values: values,
      step: decl,
    );
    _pending = pending;
    presenter(pending);
    return pending.result.whenComplete(() {
      if (identical(_pending, pending)) _pending = null;
    });
  }

  /// Restores the command an empty Enter repeats.
  void setLastCommand(String? commandId) => _lastCommandId = commandId;

  /// Reports what the interaction widget has collected so far.
  void reportInteraction({
    Vec2? lastPick,
    int? collectedPointCount,
    SelectionStep? selectionStep,
  }) {
    if (selectionStep != null) this.selectionStep = selectionStep;
    if (lastPick != null) this.lastPick = lastPick;
    if (collectedPointCount != null) {
      this.collectedPointCount = collectedPointCount;
    }
  }

  void updateSelection(CommandSelectionView? selection) {
    _updateRunning((current) => current.copyWith(selection: selection));
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _generation++;
    _pending?.cancel();
    _pending = null;
    _clearPrompt();
    _changes.close();
  }

  void _clearPrompt() {
    final prompt = _prompt;
    _prompt = null;
    prompt?.dispose();
  }

  void _updateRunning(CommandState Function(CommandRunning current) update) {
    final current = _state;
    if (current is! CommandRunning) return;
    _emit(update(current));
  }

  void _emit(CommandState next) {
    if (_disposed) return;
    _state = next;
    if (!_changes.isClosed) _changes.add(next);
  }

  void _checkNotDisposed() {
    if (_disposed) throw StateError('CommandRun for $tabId is disposed.');
  }
}

/// One outstanding interaction, handed to the workbench.
class _PendingSession implements CommandSession {
  _PendingSession({
    required this.tabId,
    required this.commandId,
    required this.spec,
    required this.values,
    required this.step,
  });

  @override
  final String tabId;

  @override
  final String commandId;

  @override
  final CommandSpec spec;

  @override
  final CommandRun values;

  @override
  final InputDecl step;

  final Completer<CommandStep?> _result = Completer<CommandStep?>();

  @override
  Future<CommandStep?> get result => _result.future;

  @override
  void submit(CommandStep step) {
    if (!_result.isCompleted) _result.complete(step);
  }

  @override
  void cancel() => submit(const CommandStep.cancel());
}
