import 'dart:async';

import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../models/command_session.dart';
import 'locked_skips.dart';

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

/// One drawing tab's current command values.
///
/// The UI sends values; this object stores them and calls the command once
/// every required parameter is present. It has no presenter and does not wait
/// for a widget. A plain map in the workspace owns these by tab id.
class CommandSession {
  CommandSession({
    required this.tabId,
    required this.definition,
    required this.session,
    required this.source,
    this.interactive = true,
    this.onChanged,
  }) : _state = CommandSessionModel(
         phase: CommandSessionPhase.idle,
         commandId: definition.id,
       );

  final String tabId;
  final CommandDefinition definition;
  final DocumentSession session;
  final ChangeSource source;
  final bool interactive;

  /// Called after every state change, so the tab cache can notify the UI.
  final void Function(CommandSessionModel state)? onChanged;

  final Map<String, Object?> _values = {};

  /// Optional interactive inputs the person declined, so the session does not
  /// ask for the same one again on the next step.
  final Set<String> _skipped = {};
  Completer<CommandResult>? _done;
  CommandSessionModel _state;
  bool _disposed = false;

  CommandSessionModel get state => _state;

  CommandParams? get values => _state.values;
  InputDecl? get current => _state.current;

  /// Starts the run. Returns the result once the command executes.
  Future<CommandResult> start({Map<String, Object?> args = const {}}) {
    final existing = _done;
    if (existing != null) return existing.future;

    final done = Completer<CommandResult>();
    _done = done;
    _decodeArguments(args);
    _advance();
    return done.future;
  }

  /// Applies one raw answer to the current input.
  Future<AddResult> add(Object? raw) async {
    final step = _state.current;
    if (_state.phase != CommandSessionPhase.collecting || step == null) {
      return const AddRejected(InputError.noCurrentInput);
    }

    if (raw is String && raw.trim().isEmpty) {
      if (step.kind == InputKind.selection || step.kind == InputKind.entity) {
        final ids = session.selection.ids.toList();
        if (ids.isEmpty) {
          if (step.required) return AddRejected(_errorFor(step.kind));
          return skip();
        }
        // A selection step takes the whole set; an entity step takes the most
        // recently picked object, which is what a single click adds.
        return _accept(step, step.kind == InputKind.entity ? ids.last : ids);
      }
      if (step.required) return AddRejected(_errorFor(step.kind));
      return skip();
    }

    final anchor = step.from == null ? null : _values[step.from!] as Vec2?;
    final value = decodeInputValue(raw, step, base: anchor);
    if (value == null) return AddRejected(_errorFor(step.kind));
    return _accept(step, value);
  }

  /// Applies values a UI adapter collected for several parameters at once.
  Future<AddResult> submit(Map<String, Object?> values) async {
    if (_state.phase != CommandSessionPhase.collecting ||
        _state.current == null) {
      return const AddRejected(InputError.noCurrentInput);
    }
    if (values.isEmpty) return const AddRejected(InputError.noCurrentInput);
    for (final entry in values.entries) {
      final decl = _declNamed(entry.key);
      if (decl == null) return const AddRejected(InputError.noCurrentInput);
      final value = entry.value;
      if (value == null) {
        if (decl.required) return AddRejected(_errorFor(decl.kind));
        continue;
      }
      _values[decl.name] = value;
      _skipped.remove(decl.name);
    }
    return _advance();
  }

  /// Leaves an optional input unsupplied.
  Future<AddResult> skip() async {
    final current = _state.current;
    if (_state.phase != CommandSessionPhase.collecting || current == null) {
      return const AddRejected(InputError.noCurrentInput);
    }
    if (current.required) return AddRejected(_errorFor(current.kind));
    _values.remove(current.name);
    _skipped.add(current.name);
    return _advance();
  }

  /// Cancels the run. The caller waiting on [start] sees a cancelled result.
  void cancel([String reason = 'Cancelled']) {
    if (_disposed) return;
    _values.clear();
    _skipped.clear();
    _publish(phase: CommandSessionPhase.idle);
    final done = _done;
    _done = null;
    if (done != null && !done.isCompleted) {
      done.complete(CommandResult.cancelled(reason));
    }
  }

  void _decodeArguments(Map<String, Object?> args) {
    for (final input in definition.inputs) {
      if (!args.containsKey(input.name)) continue;
      final base = input.from == null ? null : _values[input.from!] as Vec2?;
      final value = decodeInputValue(args[input.name], input, base: base);
      if (value != null) _values[input.name] = value;
    }
  }

  Future<AddResult> _accept(InputDecl step, Object? value) {
    _values[step.name] = value;
    _skipped.remove(step.name);
    return _advance();
  }

  Future<AddResult> _advance() async {
    final next = _nextInput();
    if (next == null) return _execute();
    _publish(
      phase: CommandSessionPhase.collecting,
      current: next,
      values: CommandParams(
        values: Map.unmodifiable(_values),
        source: source,
        interactive: interactive,
      ),
    );
    return const AddAccepted();
  }

  Future<AddResult> _execute() async {
    final done = _done;
    _publish(
      phase: CommandSessionPhase.executing,
      values: CommandParams(
        values: Map.unmodifiable(_values),
        source: source,
        interactive: interactive,
      ),
    );
    final params = CommandParams(
      values: Map.unmodifiable(_values),
      source: source,
      interactive: interactive,
    );
    session.skippedIds.clear();
    CommandResult result;
    final missing = _missingInput();
    if (missing != null) {
      result = definition.missingRequired(missing);
    } else {
      try {
        result = await definition.execute(session, params);
      } on CommandCancelled catch (cancelled) {
        result = CommandResult.cancelled(cancelled.reason);
      } catch (error) {
        result = CommandResult.failed('$error');
      }
    }
    result = noteLockedSkips(result, session, session.skippedIds);
    session.skippedIds.clear();
    _publish(phase: CommandSessionPhase.done, values: params, result: result);
    _done = null;
    if (done != null && !done.isCompleted) done.complete(result);
    return AddCompleted(result);
  }

  InputDecl? _missingInput() {
    for (final input in definition.inputs) {
      if (input.required && !_values.containsKey(input.name)) return input;
    }
    return null;
  }

  InputDecl? _nextInput() {
    for (final input in definition.inputs) {
      if (_values.containsKey(input.name)) continue;
      if (_skipped.contains(input.name)) continue;
      if (input.required) return input;
      if (interactive && input.interactive) return input;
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
    CommandParams? values,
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
    onChanged?.call(_state);
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _values.clear();
    _skipped.clear();
    final done = _done;
    if (_state.phase != CommandSessionPhase.executing) {
      _done = null;
      if (done != null && !done.isCompleted) {
        done.complete(const CommandResult.cancelled('Closed'));
      }
    }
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
