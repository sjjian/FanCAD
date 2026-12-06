import 'dart:async';

import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../models/command_session.dart';

/// What one `add` did.
sealed class AddResult {
  const AddResult();
}

final class AddAccepted extends AddResult {
  const AddAccepted();
}

final class AddRejected extends AddResult {
  const AddRejected(this.error);

  final InputError error;
}

final class AddCompleted extends AddResult {
  const AddCompleted(this.result);

  final CommandResult result;
}

/// Why the current answer could not be accepted.
enum InputError {
  noCurrentInput,
  invalidPoint,
  invalidPoints,
  invalidDistance,
  invalidAngle,
  invalidNumber,
  invalidInteger,
  invalidKeyword,
  invalidBoolean,
  invalidSelection,
  invalidEntity,
  invalidWindow,
  invalidJson,
}

/// One drawing tab's command state machine.
///
/// The UI sends values. This class decodes them against the current
/// [InputDecl], publishes the next [CommandSessionModel], and runs the command
/// when every required value is present. It never asks a question and never
/// holds a widget.
class CommandSession {
  CommandSession({
    required this.tabId,
    required this.definition,
    required this.context,
    required this.interactive,
    this.handOff = false,
    this.decorate,
  }) : _state = CommandSessionModel(
         phase: CommandSessionPhase.idle,
         commandId: definition.id,
       );

  final String tabId;
  final CommandDefinition definition;
  final CommandContext context;
  final bool interactive;

  /// Whether a caller that is not the user may wait for geometry at the canvas.
  final bool handOff;

  /// Host policy applied to the finished result, such as the locked-layer note.
  final CommandResult Function(CommandResult result)? decorate;

  final StreamController<CommandSessionModel> _changes =
      StreamController<CommandSessionModel>.broadcast(sync: true);

  CommandRun? _run;
  final Set<String> _skipped = {};
  Completer<CommandResult>? _done;
  CommandSessionModel _state;
  bool _disposed = false;

  CommandSessionModel get state => _state;
  Stream<CommandSessionModel> get changes async* {
    yield _state;
    yield* _changes.stream;
  }

  CommandRun? get values => _state.values;
  InputDecl? get current => _state.current;

  /// Starts the run. Returns the result once the command executes.
  Future<CommandResult> start({Map<String, Object?> args = const {}}) {
    final existing = _done;
    if (existing != null) return existing.future;

    final done = Completer<CommandResult>();
    _done = done;
    _run = _decodeArguments(args);
    final next = _nextInput();
    if (next == null || !interactive) {
      // A headless run still reaches the command's admission hook, so an
      // extension can report a missing parameter as a failure rather than a
      // cancellation.
      unawaited(_execute());
    } else {
      _publish(phase: CommandSessionPhase.collecting, current: next);
    }
    return done.future;
  }

  /// Applies one raw answer to the current input.
  Future<AddResult> add(Object? raw) async {
    final step = _state.current;
    final run = _run;
    if (_state.phase != CommandSessionPhase.collecting ||
        step == null ||
        run == null) {
      return const AddRejected(InputError.noCurrentInput);
    }

    if (raw is String && raw.trim().isEmpty) {
      if (step.kind == InputKind.selection) {
        final ids = context.selection.ids.toList();
        if (ids.isEmpty) {
          return const AddRejected(InputError.invalidSelection);
        }
        return _apply(_withValue(step, ids));
      }
      if (step.required) {
        return AddRejected(_errorFor(step.kind));
      }
      return skip();
    }

    final anchor = step.from == null ? null : run.value<Vec2>(step.from!);
    final value = decodeInputValue(raw, step, base: anchor);
    if (value == null) {
      return AddRejected(_errorFor(step.kind));
    }
    return _apply(_withValue(step, value));
  }

  /// Applies a multi-value step from a custom UI adapter.
  Future<AddResult> submit(CommandStep step) async {
    final current = _state.current;
    if (_state.phase != CommandSessionPhase.collecting || current == null) {
      return const AddRejected(InputError.noCurrentInput);
    }
    switch (step) {
      case CommandStepCancel():
        cancel();
        return const AddRejected(InputError.noCurrentInput);
      case CommandStepSkip():
        return skip();
      case CommandStepValues(:final values, :final extras):
        var progressed = false;
        for (final entry in values.entries) {
          final decl = _declNamed(entry.key);
          if (decl == null) {
            _withExtra(entry.key, entry.value);
            progressed = true;
            continue;
          }
          final raw = entry.value;
          if (raw == null) {
            if (decl.required) {
              return AddRejected(_errorFor(decl.kind));
            }
            _skipped.add(decl.name);
            progressed = true;
            continue;
          }
          final run = _run;
          final base = decl.from == null
              ? null
              : run?.value<Vec2>(decl.from!);
          final decoded = decodeInputValue(raw, decl, base: base);
          if (decoded == null) {
            if (decl.required) {
              return AddRejected(_errorFor(decl.kind));
            }
            continue;
          }
          _withValue(decl, decoded);
          progressed = true;
        }
        for (final entry in extras.entries) {
          _withExtra(entry.key, entry.value);
          progressed = true;
        }
        if (!progressed) {
          return const AddRejected(InputError.noCurrentInput);
        }
        return _apply(_run!);
    }
  }

  /// Leaves an optional input to its declared default.
  Future<AddResult> skip() async {
    final current = _state.current;
    if (_state.phase != CommandSessionPhase.collecting || current == null) {
      return const AddRejected(InputError.noCurrentInput);
    }
    _skipped.add(current.name);
    return _apply(_run!);
  }

  /// Cancels the run. The caller waiting on [start] sees a cancelled result.
  void cancel([String reason = 'Cancelled']) {
    if (_disposed) return;
    _run = null;
    _skipped.clear();
    _publish(phase: CommandSessionPhase.idle);
    final done = _done;
    _done = null;
    if (done != null && !done.isCompleted) {
      done.complete(CommandResult.cancelled(reason));
    }
  }

  CommandRun _decodeArguments(Map<String, Object?> args) {
    var run = CommandRun(definition.spec);
    for (final input in definition.inputs) {
      if (!args.containsKey(input.name)) continue;
      final base = input.from == null
          ? null
          : run.value<Vec2>(input.from!);
      final value = decodeInputValue(args[input.name], input, base: base);
      if (value == null) continue;
      run = CommandRun(definition.spec, {
        ...run.values,
        input.name: value,
      }, run.extras);
    }
    return run;
  }

  CommandRun _withValue(InputDecl decl, Object? value) {
    final run = _run!;
    return CommandRun(definition.spec, {
      ...run.values,
      decl.name: value,
    }, run.extras);
  }

  void _withExtra(String name, Object? value) {
    final run = _run!;
    _run = CommandRun(definition.spec, run.values, {
      ...run.extras,
      name: value,
    });
  }

  Future<AddResult> _apply(CommandRun run) async {
    _run = run;
    final next = _nextInput();
    if (next == null) return _execute();
    _publish(
      phase: CommandSessionPhase.collecting,
      values: run,
      current: next,
    );
    return const AddAccepted();
  }

  Future<AddResult> _execute() async {
    final run = _run;
    if (run == null) return const AddRejected(InputError.noCurrentInput);
    final done = _done;
    _publish(
      phase: CommandSessionPhase.executing,
      values: run,
      current: null,
    );
    CommandResult result;
    try {
      result = await definition.runPrepared(run, context);
    } on CommandCancelled catch (cancelled) {
      result = CommandResult.cancelled(cancelled.reason);
    } catch (error) {
      result = CommandResult.failed('$error');
    }
    result = decorate?.call(result) ?? result;
    _run = null;
    _skipped.clear();
    _publish(
      phase: CommandSessionPhase.done,
      values: run,
      result: result,
    );
    _done = null;
    if (done != null && !done.isCompleted) done.complete(result);
    return AddCompleted(result);
  }

  InputDecl? _nextInput() {
    final run = _run;
    if (run == null) return null;
    for (final input in definition.inputs) {
      if (run.has(input.name) || _skipped.contains(input.name)) continue;
      if (input.required) return input;
      if (interactive && input.interactive) return input;
      if (handOff && input.handOff) return input;
    }
    return null;
  }

  InputDecl? _declNamed(String name) {
    for (final input in definition.inputs) {
      if (input.name == name) return input;
    }
    return null;
  }

  void _publish({
    required CommandSessionPhase phase,
    CommandRun? values,
    InputDecl? current,
    CommandResult? result,
  }) {
    if (_disposed) return;
    _state = CommandSessionModel(
      phase: phase,
      commandId: definition.id,
      values: values ?? _state.values,
      current: current,
      result: result,
    );
    if (!_changes.isClosed) _changes.add(_state);
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _run = null;
    _skipped.clear();
    final done = _done;
    // A command that closes its own tab is still executing. Its result belongs
    // to the caller, so only a waiting collection is cancelled here.
    if (_state.phase != CommandSessionPhase.executing) {
      _done = null;
      if (done != null && !done.isCompleted) {
        done.complete(const CommandResult.cancelled('Closed'));
      }
    }
    _changes.close();
  }
}

InputError _errorFor(InputKind kind) => switch (kind) {
  InputKind.point => InputError.invalidPoint,
  InputKind.points => InputError.invalidPoints,
  InputKind.distance => InputError.invalidDistance,
  InputKind.angle => InputError.invalidAngle,
  InputKind.number => InputError.invalidNumber,
  InputKind.integer => InputError.invalidInteger,
  InputKind.text => InputError.invalidJson,
  InputKind.keyword => InputError.invalidKeyword,
  InputKind.confirm => InputError.invalidBoolean,
  InputKind.selection => InputError.invalidSelection,
  InputKind.entity => InputError.invalidEntity,
  InputKind.window => InputError.invalidWindow,
  InputKind.json => InputError.invalidJson,
};
