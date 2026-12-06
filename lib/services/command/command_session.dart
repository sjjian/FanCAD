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
/// The UI sends values; this class applies them to the [CommandChain], publishes
/// the next [CommandSessionModel], and runs the command when every required
/// value is present. It never asks a question and never holds a widget.
class CommandSession {
  CommandSession({
    required this.tabId,
    required this.definition,
    required this.context,
    required this.interactive,
    this.decorate,
  }) : _state = CommandSessionModel(
         phase: CommandSessionPhase.idle,
         commandId: definition.id,
       );

  final String tabId;
  final CommandDefinition definition;
  final CommandContext context;
  final bool interactive;

  /// Host policy applied to the finished result, such as the locked-layer note.
  final CommandResult Function(CommandResult result)? decorate;

  final StreamController<CommandSessionModel> _changes =
      StreamController<CommandSessionModel>.broadcast(sync: true);

  CommandChain? _chain;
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
    _chain = definition.chain(context, args: args).readArguments();
    final next = _nextInput();
    if (next == null) {
      unawaited(_execute());
    } else if (!interactive) {
      final missing = next;
      _chain = null;
      _publish(
        phase: CommandSessionPhase.done,
        result: CommandResult.failed(
          '${definition.title} needs ${missing.name}.',
        ),
      );
      done.complete(_state.result!);
    } else {
      _publish(phase: CommandSessionPhase.collecting, current: next);
    }
    return done.future;
  }

  /// Applies one raw answer to the current input.
  Future<AddResult> add(Object? raw) async {
    final step = _state.current;
    final chain = _chain;
    if (_state.phase != CommandSessionPhase.collecting ||
        step == null ||
        chain == null) {
      return const AddRejected(InputError.noCurrentInput);
    }

    if (raw is String && raw.trim().isEmpty) {
      if (step.kind == InputKind.selection) {
        final ids = context.selection.ids.toList();
        if (ids.isEmpty) {
          return const AddRejected(InputError.invalidSelection);
        }
        return _apply(chain.add(ids));
      }
      if (step.required) {
        return AddRejected(_errorFor(step.kind));
      }
      return _apply(chain.skipInput(step));
    }

    final anchor = step.from == null
        ? null
        : chain.data.value<Vec2>(step.from!);
    final value = decodeInputValue(raw, step, base: anchor);
    if (value == null) {
      return AddRejected(_errorFor(step.kind));
    }
    return _apply(chain.add(value));
  }

  /// Applies a multi-value step from a custom UI adapter.
  Future<AddResult> submit(CommandStep step) async {
    final chain = _chain;
    final current = _state.current;
    if (_state.phase != CommandSessionPhase.collecting ||
        chain == null ||
        current == null) {
      return const AddRejected(InputError.noCurrentInput);
    }
    if (step is CommandStepCancel) {
      cancel();
      return const AddRejected(InputError.noCurrentInput);
    }
    final next = chain.applyStep(current, step);
    if (next == null) {
      return const AddRejected(InputError.noCurrentInput);
    }
    return _apply(next);
  }

  /// Leaves an optional input to its declared default.
  Future<AddResult> skip() async {
    final chain = _chain;
    final current = _state.current;
    if (_state.phase != CommandSessionPhase.collecting ||
        chain == null ||
        current == null) {
      return const AddRejected(InputError.noCurrentInput);
    }
    return _apply(chain.skipInput(current));
  }

  /// Cancels the run. The caller waiting on [start] sees a cancelled result.
  void cancel([String reason = 'Cancelled']) {
    if (_disposed) return;
    _chain = null;
    _publish(phase: CommandSessionPhase.idle);
    final done = _done;
    _done = null;
    if (done != null && !done.isCompleted) {
      done.complete(CommandResult.cancelled(reason));
    }
  }

  Future<AddResult> _apply(CommandChain chain) async {
    _chain = chain;
    final next = _nextInput();
    if (next == null) return _execute();
    _publish(
      phase: CommandSessionPhase.collecting,
      values: chain.data,
      current: next,
    );
    return const AddAccepted();
  }

  Future<AddResult> _execute() async {
    final chain = _chain;
    if (chain == null) return const AddRejected(InputError.noCurrentInput);
    _publish(
      phase: CommandSessionPhase.executing,
      values: chain.data,
      current: null,
    );
    CommandResult result;
    try {
      result = await definition.execute(chain.data, context);
    } on CommandCancelled catch (cancelled) {
      result = CommandResult.cancelled(cancelled.reason);
    } catch (error) {
      result = CommandResult.failed('$error');
    }
    result = decorate?.call(result) ?? result;
    _chain = null;
    _publish(
      phase: CommandSessionPhase.done,
      values: chain.data,
      result: result,
    );
    final done = _done;
    _done = null;
    if (done != null && !done.isCompleted) done.complete(result);
    return AddCompleted(result);
  }

  InputDecl? _nextInput() {
    final chain = _chain;
    if (chain == null) return null;
    for (final input in definition.inputs) {
      if (chain.data.has(input.name) || chain.skipped.contains(input.name)) {
        continue;
      }
      if (!input.required && !(interactive && input.interactive)) continue;
      return input;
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
    _chain = null;
    final done = _done;
    _done = null;
    if (done != null && !done.isCompleted) {
      done.complete(const CommandResult.cancelled('Closed'));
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
