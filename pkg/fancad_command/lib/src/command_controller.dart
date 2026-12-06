import 'dart:async';

import 'package:fancad_core/fancad_core.dart';

import 'command.dart';
import 'command_context.dart';
import 'command_input.dart';
import 'command_registry.dart';
import 'command_services.dart';
import 'command_state.dart';

/// Host capabilities a [CommandController] needs while it runs one command.
///
/// The controller itself stays free of tabs, widgets and tools. A host answers
/// how to build the input for this tab, how to drop a prompt and how to cancel
/// the tools the command installed.
abstract interface class CommandControllerHost {
  CommandRegistry get commandRegistry;
  CommandServices get commandServices;

  /// Builds the input the command will prompt through.
  ///
  /// Called from inside the registry's context builder, so [params] are the
  /// parameters for the command actually being invoked, not the descriptor's
  /// advertised list.
  CommandInput createInput({
    required CommandController controller,
    required CommandDescriptor descriptor,
    required DocumentSession session,
    required CommandArgs args,
    required List<CommandParam> params,
  });

  /// Drops the pending prompt for [tabId] without touching another tab.
  void cancelPrompt(String tabId, String reason);

  /// Cancels any tool the superseded command installed on [tabId].
  void cancelTools(String tabId);
}

/// Host callbacks used by the interactive input to report the current step.
///
/// Kept separate from [CommandController] so the input implementation can
/// report state without exposing `run`/`cancel` to every prompt helper.
abstract interface class CommandStepSink {
  void beginPrompt(CommandPromptView prompt);
  void updateInput(CommandInputView input);
  void updateSelection(CommandSelectionView? selection);
  void endPrompt();
  void setStatus(String status);
}

/// The prompt operations a command line or tests can drive through the
/// controller.
///
/// The interactive input implements this; the controller delegates to it so
/// callers never need to reach for the prompt state object itself.
abstract interface class CommandPromptControls {
  /// Identity of the underlying prompt state, used by hosts to subscribe.
  String get inputId;

  bool get candidatesOpen;
  bool get hasCandidateSource;
  InputCandidate? get highlightedCandidate;
  CommandInputView get view;

  void openCandidates();
  void closeCandidates({bool forEscape = false});
  void moveCandidate(int delta);
  void updateQuery(String text);
  void syncText(String text);
  bool takeEscapeConsumed();
  void forgetEscapeConsumed();
}

/// Drives one drawing tab's command session and publishes its state.
///
/// The controller is the single management point for a tab: it starts and
/// supersedes commands, owns the last repeatable command, and folds prompt,
/// input and selection reports into one [CommandState]. Hosts cache one
/// controller per tab, so switching drawings only switches which state the UI
/// renders.
class CommandController implements CommandStepSink {
  CommandController({required this.tabId, required this.host});

  /// Drawing tab this controller belongs to.
  final String tabId;

  /// Application hooks the controller cannot own itself.
  final CommandControllerHost host;

  final StreamController<CommandState> _changes =
      StreamController<CommandState>.broadcast(sync: true);

  CommandState _state = const CommandState.idle();

  /// Incremented whenever a new session supersedes the previous one.
  ///
  /// A finished command compares its token before publishing idle, so an old
  /// run cannot clear the state of the command that replaced it.
  int _generation = 0;

  CommandInput? _input;
  CommandPromptControls? _promptControls;
  String? _lastCommandId;
  bool _disposed = false;

  /// Current state for this tab.
  CommandState get state => _state;

  /// State changes, beginning with the current value for each listener.
  Stream<CommandState> get changes async* {
    yield _state;
    yield* _changes.stream;
  }

  /// The input of the running command, or null when the tab is idle.
  CommandInput? get input => _input;

  /// The prompt operations for the current step, or null when none is open.
  CommandPromptControls? get promptControls => _promptControls;

  /// Connects the interactive prompt to this controller's state.
  void bindPromptControls(CommandPromptControls? controls) {
    _promptControls = controls;
  }

  /// The command an empty Enter repeats on this tab, or null.
  String? get lastCommandId => _lastCommandId;

  /// Runs [descriptor] on this tab, superseding whatever was waiting.
  Future<CommandResult> run({
    required CommandDescriptor descriptor,
    required DocumentSession session,
    Map<String, Object?> args = const {},
    ChangeSource source = ChangeSource.user,
  }) async {
    _checkNotDisposed();
    final generation = ++_generation;
    final previous = _input;
    if (previous != null) {
      host.cancelPrompt(tabId, 'Superseded by ${descriptor.id}');
      previous.cancel();
      _input = null;
      host.cancelTools(tabId);
    }
    _emit(
      CommandState.running(
        commandId: descriptor.id,
        title: descriptor.title,
        source: source,
      ),
    );

    CommandInput? active;
    CommandResult? result;
    try {
      result = await host.commandRegistry.run(
        descriptor.id,
        args: args,
        source: source,
        contextBuilder: (each) {
          final commandArgs = CommandArgs(args);
          final input = host.createInput(
            controller: this,
            descriptor: descriptor,
            session: session,
            args: commandArgs,
            params: each.params,
          );
          active = input;
          _input = input;
          return CommandContext(
            session: session,
            args: commandArgs,
            input: input,
            services: host.commandServices,
            source: source,
            commandId: each.id,
          );
        },
      );
      if (result.isOk && descriptor.repeatable) {
        _lastCommandId = descriptor.id;
      }
      return result;
    } finally {
      if (generation == _generation) {
        if (result?.isOk == true) {
          active?.finish();
        } else {
          active?.cancel();
        }
        if (identical(_input, active)) _input = null;
        _promptControls = null;
        _emit(CommandState.idle(lastCommandId: _lastCommandId));
      }
    }
  }

  /// Registers [input] as this tab's prompt without running a command.
  ///
  /// This is the AI/MCP hand-off path: arguments answered what they could, and
  /// the missing value now waits for the crosshair. The caller ends it with
  /// [end].
  void attach({
    required CommandDescriptor descriptor,
    required CommandInput input,
    ChangeSource source = ChangeSource.user,
  }) {
    _checkNotDisposed();
    _generation++;
    _input = input;
    _emit(
      CommandState.running(
        commandId: descriptor.id,
        title: descriptor.title,
        source: source,
      ),
    );
  }

  /// Clears an attached session after its caller finished the command.
  void end() {
    _generation++;
    _input = null;
    _promptControls = null;
    _emit(CommandState.idle(lastCommandId: _lastCommandId));
  }

  /// Cancels the command waiting on this tab.
  void cancel([String reason = 'Cancelled']) {
    if (_disposed) return;
    _generation++;
    host.cancelPrompt(tabId, reason);
    _input?.cancel();
    _input = null;
    _promptControls = null;
    _emit(CommandState.idle(lastCommandId: _lastCommandId));
  }

  /// Restores the command an empty Enter repeats.
  ///
  /// Internal steps such as the form selection helper run through the normal
  /// command path, so they would otherwise become the repeated command even
  /// though the user never typed them.
  void setLastCommand(String? commandId) {
    if (_lastCommandId == commandId) return;
    _lastCommandId = commandId;
    if (_state is CommandIdle) {
      _emit(CommandState.idle(lastCommandId: commandId));
    }
  }

  /// Opens the current prompt's candidate list.
  void openCandidates() => _promptControls?.openCandidates();

  /// Hides the current prompt's candidate list.
  void closeCandidates({bool forEscape = false}) =>
      _promptControls?.closeCandidates(forEscape: forEscape);

  /// Moves the highlighted candidate row.
  void moveCandidate(int delta) => _promptControls?.moveCandidate(delta);

  /// Records text typed into the prompt.
  void updateQuery(String text) => _promptControls?.updateQuery(text);

  /// Mirrors text already shown in the prompt field.
  void syncText(String text) => _promptControls?.syncText(text);

  /// Whether an Escape that closed the list already happened.
  bool takeEscapeConsumed() => _promptControls?.takeEscapeConsumed() ?? false;

  /// Drops the note when another key proves the Escape press has passed.
  void forgetEscapeConsumed() => _promptControls?.forgetEscapeConsumed();

  @override
  void beginPrompt(CommandPromptView prompt) {
    _updateRunning((current) => current.copyWith(prompt: prompt));
  }

  @override
  void updateInput(CommandInputView input) {
    _updateRunning((current) => current.copyWith(input: input));
  }

  @override
  void updateSelection(CommandSelectionView? selection) {
    _updateRunning((current) => current.copyWith(selection: selection));
  }

  @override
  void endPrompt() {
    _updateRunning(
      (current) => current.copyWith(prompt: null, input: null, selection: null),
    );
  }

  @override
  void setStatus(String status) {
    _updateRunning((current) => current.copyWith(status: status));
  }

  /// Releases the controller when its tab closes.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _generation++;
    _input?.cancel();
    _input = null;
    _promptControls = null;
    _changes.close();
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
    if (_disposed) {
      throw StateError('CommandController for $tabId is disposed.');
    }
  }
}
