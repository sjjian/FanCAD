import 'package:fancad_core/fancad_core.dart';

import 'command_input.dart';
import 'value/input_value.dart';

/// A non-interactive [CommandInput] that answers every prompt from a supplied
/// argument map.
///
/// This is what lets an AI tool call or a plugin script drive commands that
/// were written for the crosshair. A prompt tied to a declared parameter is
/// answered by name first; an ad-hoc prompt falls back to the next unconsumed
/// parameter of a matching type. A command that asks for two points in sequence
/// is therefore satisfied by `{'start': [0,0], 'end': [10,10]}` without knowing
/// anything about the caller.
class HeadlessCommandInput extends CommandInput {
  HeadlessCommandInput({
    required this.args,
    required List<CommandParam> params,
    SelectionSet? selection,
    this.log,
  }) : _params = params,
       _selection = selection;

  final CommandArgs args;
  final List<CommandParam> _params;
  final SelectionSet? _selection;

  /// Receives everything the command would have printed to the command line.
  /// The AI layer feeds this back to the model as the tool's transcript.
  final void Function(String message)? log;

  @override
  final List<String> transcript = [];

  bool _cancelled = false;
  Vec2? _lastPick;

  @override
  bool get isInteractive => false;

  /// An unanswered prompt is an error, not a canvas pick.
  @override
  bool get canHandOff => false;

  @override
  bool get isCancelled => _cancelled;

  @override
  void cancel() => _cancelled = true;

  /// The next unconsumed parameter this prompt can answer, or null.
  CommandParam? _nextParam(InputSpec<Object?> prompt) {
    for (final param in _params) {
      final name = param.name;
      if (name == null || args.isConsumed(name)) continue;
      if (!prompt.accepts(param)) continue;
      return param;
    }
    return null;
  }

  Never _missing(String message) =>
      throw CommandCancelled('No value supplied for prompt: "$message"');

  @override
  Vec2? get lastPick => _lastPick;

  @override
  Future<T?> ask<T>(InputSpec<T> spec) async {
    final action = spec.effectivePresentation.action;
    if (spec is WindowInputSpec) {
      final points = _takePoints(spec, max: 2);
      if (points.length != 2) _missing(action);
      return spec.unwrap(InputValue.points(points)).value;
    }
    if (spec is PointRunInputSpec) {
      final runSpec = spec as PointRunInputSpec;
      final points = _takePoints(runSpec, max: runSpec.maxPoints);
      if (points.length < runSpec.minPoints) _missing(action);
      if (points.isNotEmpty) _lastPick = points.last;
      return points as T?;
    }
    if (spec is PointOrKeywordInputSpec) {
      // A vertex loop ends when the caller runs out of arguments. A declared
      // point that was reached but had no value is a missing input instead.
      final param = _nextParam(spec);
      if (param == null) return null;
      final name = param.name!;
      args.consume(name);
      final value =
          args.value(name, param) ??
          (param.defaultValue == null
              ? null
              : param.encode(param.defaultValue!));
      if (value == null) {
        if (param is PointInputSpec) _missing(action);
        return null;
      }
      final inner = spec as PointOrKeywordInputSpec;
      final decoded = inner.unwrap(value);
      if (!decoded.canAccept) _missing(action);
      final resolved = inner.validate(decoded.value!);
      if (resolved.isPoint) _lastPick = resolved.point;
      return resolved as T;
    }

    var value = _takeValue(spec);
    if (value == null && spec is SelectionInputSpec) {
      final selectionSpec = spec as SelectionInputSpec;
      if (selectionSpec.useExistingSelection) {
        final existing = _selection?.ids.toList();
        if (existing != null && existing.isNotEmpty) {
          value = InputValue.selection(existing);
        }
      }
    }
    if (value == null) return _empty(spec, action) as T?;

    final decoded = spec.unwrap(value);
    if (!decoded.canAccept) _missing(action);
    final resolved = spec.validate(decoded.value as T);
    if (resolved is Vec2) _lastPick = resolved;
    if (resolved is PointOrKeyword && resolved.isPoint) {
      _lastPick = resolved.point;
    }
    return resolved;
  }

  /// A named argument first, then the next unconsumed parameter this prompt
  /// accepts.
  InputValue? _takeValue(InputSpec<Object?> spec) {
    final name = spec.name;
    if (name != null && !args.isConsumed(name)) {
      final value = args.value(name, spec);
      if (value != null) {
        args.consume(name);
        return value;
      }
    }
    final param = _nextParam(spec);
    if (param == null) return null;
    final paramName = param.name!;
    args.consume(paramName);
    return args.value(paramName, param) ??
        (param.defaultValue == null ? null : param.encode(param.defaultValue!));
  }

  /// Collects up to [max] accepted point parameters into one run.
  List<Vec2> _takePoints(InputSpec<Object?> prompt, {int? max}) {
    final points = <Vec2>[];
    while (max == null || points.length < max) {
      final param = _nextParam(prompt);
      if (param == null) break;
      final name = param.name!;
      args.consume(name);
      final value = args.value(name, param);
      if (value == null) {
        final fallback = param.defaultValue;
        if (fallback == null) break;
        final decoded = prompt.unwrap(param.encode(fallback)).value;
        if (decoded is Vec2) points.add(decoded);
        if (decoded is List<Vec2>) points.addAll(decoded);
        continue;
      }
      switch (value) {
        case PointValue(:final x, :final y):
          points.add(Vec2(x, y));
        case PointsValue(points: final run):
          points.addAll(run);
        default:
          break;
      }
    }
    return points;
  }

  Object? _empty(InputSpec<Object?> spec, String action) {
    if (spec.emptyPolicy == InputEmptyPolicy.finish ||
        spec.emptyPolicy == InputEmptyPolicy.acceptNull ||
        !spec.required) {
      return null;
    }
    if (spec.defaultValue != null) return spec.defaultValue;
    _missing(action);
  }

  @override
  void write(String message) {
    transcript.add(message);
    log?.call(message);
  }

  @override
  void status(String message) {
    log?.call(message);
  }

  // There is no canvas behind a scripted or AI-driven run, so feedback is
  // discarded rather than being something every command has to guard.
  @override
  void setPreview(PreviewBuilder? builder) {}

  @override
  void setMarkers(List<Vec2> points) {}
}
