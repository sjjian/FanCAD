import 'dart:math' as math;

import 'package:fancad_core/fancad_core.dart';

import 'command.dart';
import 'input/command_input_base.dart';
import 'input/input_spec.dart';
import 'param.dart';

/// A non-interactive [CommandInput] that answers every prompt from a supplied
/// argument map.
///
/// This is what lets an AI tool call or a plugin script drive commands that
/// were written for the crosshair. Prompts are matched to arguments in
/// declaration order, so a command that asks for two points in sequence is
/// satisfied by `{'start': [0,0], 'end': [10,10]}` without the command knowing
/// anything about the caller.
class ArgsCommandInput extends CommandInputBase {
  ArgsCommandInput({
    required this.args,
    required List<ParamSpec> params,
    SelectionSet? selection,
    this.log,
  }) : _params = params,
       _selection = selection;

  final CommandArgs args;
  final List<ParamSpec> _params;
  final SelectionSet? _selection;

  /// Receives everything the command would have printed to the command line.
  /// The AI layer feeds this back to the model as the tool's transcript.
  final void Function(String message)? log;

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

  void cancel() => _cancelled = true;

  /// The next unconsumed parameter of one of [types], or null.
  ParamSpec? _nextParam(Set<ParamType> types) {
    for (final param in _params) {
      if (args.isConsumed(param.name)) continue;
      if (!types.contains(param.type)) continue;
      return param;
    }
    return null;
  }

  Object? _take(Set<ParamType> types) {
    final param = _nextParam(types);
    if (param == null) return null;
    args.consume(param.name);
    final value = args[param.name];
    return value ?? param.defaultValue;
  }

  Never _missing(String message) =>
      throw CommandCancelled('No value supplied for prompt: "$message"');

  @override
  Vec2? get lastPick => _lastPick;

  @override
  Future<T?> ask<T>(InputSpec<T> spec) async {
    final action = spec.presentation.action;

    if (spec is PointInputSpec) {
      final parsed = CommandArgs.parsePoint(_take(spec.paramTypes));
      if (parsed == null) {
        if (spec.emptyPolicy == InputEmptyPolicy.finish ||
            spec.emptyPolicy == InputEmptyPolicy.acceptNull) {
          return null;
        }
        _missing(action);
      }
      _lastPick = parsed;
      return parsed as T?;
    }

    if (spec is PointOrKeywordInputSpec) {
      final pointKeywordSpec = spec as PointOrKeywordInputSpec;
      final pointParam = _nextParam({ParamType.point});
      if (pointParam != null) {
        args.consume(pointParam.name);
        final value = args[pointParam.name] ?? pointParam.defaultValue;
        final parsed = CommandArgs.parsePoint(value);
        if (parsed != null) {
          _lastPick = parsed;
          return PointOrKeyword.point(parsed) as T?;
        }
        final raw = value?.toString();
        if (raw != null) {
          final matched = matchKeyword(raw, pointKeywordSpec.keywords);
          if (matched != null) {
            return PointOrKeyword.keyword(matched) as T?;
          }
        }
        // A declared point param with no value is a missing required prompt,
        // not "the caller is done". Extra vertices have no ParamSpec and fall
        // through to the null below.
        _missing(action);
      }
      final choice = _take({ParamType.choice, ParamType.text});
      if (choice != null) {
        final matched = matchKeyword(
          choice.toString(),
          pointKeywordSpec.keywords,
        );
        if (matched != null) return PointOrKeyword.keyword(matched) as T?;
      }
      return null;
    }

    if (spec is PointRunInputSpec) {
      final runSpec = spec as PointRunInputSpec;
      final points = <Vec2>[];
      while (runSpec.maxPoints == null || points.length < runSpec.maxPoints!) {
        final parsed = CommandArgs.parsePoint(_take(runSpec.paramTypes));
        if (parsed == null) break;
        points.add(parsed);
        _lastPick = parsed;
      }
      if (points.length < runSpec.minPoints) _missing(action);
      return points as T?;
    }

    if (spec is DistanceInputSpec) {
      final distanceSpec = spec as DistanceInputSpec;
      final parsed = _asDouble(_take(distanceSpec.paramTypes));
      if (parsed == null) _missing(action);
      return validateValue(distanceSpec, parsed) as T?;
    }

    if (spec is AngleInputSpec) {
      final angleSpec = spec as AngleInputSpec;
      final degrees = _asDouble(_take(angleSpec.paramTypes));
      if (degrees == null) _missing(action);
      // ParamType.angle is degrees on the wire, radians internally.
      final parsed = validateValue(angleSpec, degrees);
      return (parsed * math.pi / 180) as T?;
    }

    if (spec is NumberInputSpec) {
      final numberSpec = spec as NumberInputSpec;
      final parsed =
          _asDouble(_take(numberSpec.paramTypes)) ?? numberSpec.defaultValue;
      if (parsed == null) _missing(action);
      return validateValue(numberSpec, parsed) as T?;
    }

    if (spec is IntegerInputSpec) {
      final integerSpec = spec as IntegerInputSpec;
      final parsed =
          _asDouble(_take(integerSpec.paramTypes))?.round() ??
          integerSpec.defaultValue;
      if (parsed == null) _missing(action);
      return validateValue(integerSpec, parsed) as T?;
    }

    if (spec is TextInputSpec) {
      final textSpec = spec as TextInputSpec;
      final parsed =
          _take(textSpec.paramTypes)?.toString() ?? textSpec.defaultValue;
      if (parsed == null) _missing(action);
      return validateValue(textSpec, parsed) as T?;
    }

    if (spec is KeywordInputSpec) {
      final keywordSpec = spec as KeywordInputSpec;
      final raw =
          _take(keywordSpec.paramTypes)?.toString() ??
          keywordSpec.defaultOption;
      if (raw == null) _missing(action);
      final matched = matchKeyword(raw, keywordSpec.options) ?? raw;
      return validateValue(keywordSpec, matched) as T?;
    }

    if (spec is ConfirmInputSpec) {
      final confirmSpec = spec as ConfirmInputSpec;
      final value = _take(confirmSpec.paramTypes);
      if (value == null) return confirmSpec.defaultValue as T?;
      return (CommandArgs({'v': value}).boolean('v') ??
              confirmSpec.defaultValue)
          as T?;
    }

    if (spec is SelectionInputSpec) {
      final selectionSpec = spec as SelectionInputSpec;
      final param = _nextParam(selectionSpec.paramTypes);
      if (param != null) {
        args.consume(param.name);
        final ids = args.ids(param.name);
        if (ids != null && ids.isNotEmpty) return ids as T?;
      }
      if (selectionSpec.useExistingSelection) {
        final existing = _selection?.ids.toList();
        if (existing != null && existing.isNotEmpty) return existing as T?;
      }
      _missing(action);
    }

    if (spec is WindowInputSpec) {
      final first = CommandArgs.parsePoint(_take(spec.paramTypes));
      final second = CommandArgs.parsePoint(_take(spec.paramTypes));
      if (first == null || second == null) _missing(action);
      return Bounds2.fromCorners(first, second) as T?;
    }

    throw UnsupportedError('Unsupported input spec: ${spec.runtimeType}');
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

  static double? _asDouble(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.trim());
    return null;
  }

  /// Resolves an AutoCAD-style keyword: exact match, then unique prefix.
  static String? matchKeyword(String input, List<String> options) {
    final normalized = input.trim().toLowerCase();
    if (normalized.isEmpty) return null;
    for (final option in options) {
      if (option.toLowerCase() == normalized) return option;
    }
    final matches = [
      for (final option in options)
        if (option.toLowerCase().startsWith(normalized)) option,
    ];
    return matches.length == 1 ? matches.first : null;
  }
}
