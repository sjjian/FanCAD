import 'dart:async';

import 'package:fancad_command/host.dart';
import 'package:fancad_core/fancad_core.dart';

import 'command_prompt_state.dart';
import 'command_state.dart';

/// Host capabilities a [CommandRun] needs while it runs one command.
///
/// The run itself stays free of tabs, widgets and tools. A host answers
/// how to build the input for this tab, how to drop a prompt and how to cancel
/// the tools the command installed.
abstract interface class CommandRunHost {
  CommandRegistry get commandRegistry;
  CommandServices get commandServices;

  /// Builds the input the command will prompt through.
  ///
  /// Called from inside the registry's context builder, so [params] are the
  /// parameters for the command actually being invoked, not the descriptor's
  /// advertised list.
  CommandInput createInput({
    required CommandRun run,
    required CommandDescriptor descriptor,
    required DocumentSession session,
    required CommandArgs args,
    required List<CommandParam> params,
  });
}

/// Drives one drawing tab's command session and publishes its state.
///
/// The run is the single management point for a tab: it starts and
/// supersedes commands, owns the last repeatable command, and folds prompt,
/// input and selection reports into one [CommandState]. Hosts cache one
/// run per tab, so switching drawings only switches which state the UI
/// renders.
class CommandRun {
  CommandRun({required this.tabId, required CommandRunHost Function() hostOf})
    : _hostOf = hostOf;

  /// Drawing tab this run belongs to.
  final String tabId;

  final CommandRunHost Function() _hostOf;

  /// Application hooks the run cannot own itself.
  ///
  /// Resolved on use, because the runtime is created before the workbench has
  /// bound the interactive host.
  CommandRunHost get host => _hostOf();

  final StreamController<CommandState> _changes =
      StreamController<CommandState>.broadcast(sync: true);

  CommandState _state = const CommandState.idle();

  /// Incremented whenever a new session supersedes the previous one.
  ///
  /// A finished command compares its token before publishing idle, so an old
  /// run cannot clear the state of the command that replaced it.
  int _generation = 0;

  CommandInput? _input;
  CommandPromptState? _prompt;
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

  /// The live prompt this tab is waiting on, opened on first use.
  ///
  /// The run owns it: the interactive input reads its state, and hosts
  /// read it only to drive the field and the candidate list. The prompt
  /// message itself is on the command line, not here.
  CommandPromptState get promptState {
    final existing = _prompt;
    if (existing != null) return existing;
    final prompt = CommandPromptState();
    _prompt = prompt;
    return prompt;
  }

  /// The prompt operations for the current step, or null when none is open.
  CommandPromptState? get promptControls => _prompt;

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
    _clearPrompt();
    final previous = _input;
    if (previous != null) {
      previous.cancel();
      _input = null;
    }
    _emit(CommandState.running(commandId: descriptor.id));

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
            run: this,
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
        _clearPrompt();
        _emit(const CommandState.idle());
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
    _clearPrompt();
    _input = input;
    _emit(CommandState.running(commandId: descriptor.id));
  }

  /// Clears an attached session after its caller finished the command.
  void end() {
    _generation++;
    _input = null;
    _clearPrompt();
    _emit(const CommandState.idle());
  }

  /// Restores the command an empty Enter repeats.
  ///
  /// Internal steps such as the form selection helper run through the normal
  /// command path, so they would otherwise become the repeated command even
  /// though the user never typed them. Nothing renders this, so it does not
  /// republish the idle state.
  void setLastCommand(String? commandId) => _lastCommandId = commandId;

  void updateSelection(CommandSelectionView? selection) {
    _updateRunning((current) => current.copyWith(selection: selection));
  }

  /// Releases the run when its tab closes.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _generation++;
    _input?.cancel();
    _input = null;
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
    if (_disposed) {
      throw StateError('CommandRun for $tabId is disposed.');
    }
  }
}
