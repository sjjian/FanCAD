import 'dart:convert';
import 'dart:math' as math;

import 'package:fancad_core/fancad_core.dart';
import 'package:meta/meta.dart';

part 'command_input_point.dart';
part 'command_input_point_or_keyword.dart';
part 'command_input_point_run.dart';
part 'command_input_distance.dart';
part 'command_input_angle.dart';
part 'command_input_number.dart';
part 'command_input_integer.dart';
part 'command_input_text.dart';
part 'command_input_keyword.dart';
part 'command_input_confirm.dart';
part 'command_input_selection.dart';
part 'command_input_entity.dart';
part 'command_input_window.dart';
part 'command_input_json.dart';
part 'command_input_headless.dart';

/// The type of a command parameter.
///
/// The same declaration drives three consumers: the interactive command line
/// (which prompt to show), the plugin bridge (how to decode a JSON value), and
/// the AI tool schema (what JSON Schema to advertise). Keeping one enum means a
/// command author cannot accidentally support one entry point but not another.
enum ParamType {
  /// Free text.
  text,

  /// A real number.
  number,

  /// A whole number.
  integer,

  /// True or false, prompted as a Yes/No keyword.
  boolean,

  /// A 2D model-space coordinate, picked with the crosshair.
  point,

  /// A length, picked as two points or typed.
  distance,

  /// An angle in degrees on the wire, radians internally.
  angle,

  /// A single entity, picked by clicking.
  entity,

  /// A set of entities, picked by window or by clicking.
  selection,

  /// A layer name, offered as a dropdown.
  layer,

  /// A block name.
  block,

  /// One of the choices declared by a keyword input.
  choice,

  /// An arbitrary JSON object, for plugin-defined payloads.
  json,

  /// A list of 2D vertices, advertised as `[[x, y], ...]`.
  points,
}

/// Builds the standard presentation for one prompt.
///
/// Each spec's `.prompt` constructor calls this, so hosts no longer need to
/// know which options or default label a concrete input type shows.
InputPresentation _prompt(
  String message, {
  List<String> options = const [],
  String? defaultLabel,
}) => InputPresentation(
  action: message,
  placeholder: message,
  options: [for (final option in options) InputOption(option)],
  defaultLabel: defaultLabel,
);

/// How an empty answer is treated.
enum InputEmptyPolicy {
  /// Required: an empty Enter reports an error and stays in the input.
  invalid,

  /// Optional: an empty Enter is accepted as no value.
  acceptNull,

  /// An empty Enter uses the declared default.
  acceptDefault,

  /// An empty Enter finishes the step without producing a value.
  finish,
}

/// How a name input resolves its value.
enum InputNameMode {
  /// Free text with no candidate list.
  free,

  /// An existing name. The input filters candidates and rejects unknown values.
  existing,

  /// A new name. The input validates uniqueness but offers no candidates.
  newName,
}

/// Whether a selection step accepts one object or many.
enum SelectionMode { single, multiple }

/// How a selection step seeds the canvas selection.
enum SelectionInitial {
  /// Keep the current selection as the starting value.
  keep,

  /// Clear the canvas selection when the step starts.
  clear,
}

/// A point pick that can also accept a keyword at the same prompt.
///
/// This is what makes `Specify next point or [Undo/Close]:` one question
/// instead of two: the pointer supplies a [point], the command line can supply
/// either a coordinate or a [keyword], and Escape still finishes.
@immutable
class PointOrKeyword {
  const PointOrKeyword.point(this.point) : keyword = null;
  const PointOrKeyword.keyword(this.keyword) : point = null;

  final Vec2? point;
  final String? keyword;

  bool get isPoint => point != null;
  bool get isKeyword => keyword != null;
}

/// One value a command needs, whether it comes from a caller or a prompt.
///
/// A named spec is a public parameter: it appears in `CommandDescriptor.params`,
/// the AI and MCP schema, and the command line's positional binding. A spec
/// without a name is one runtime prompt, such as a repeated vertex or a
/// confirmation, and is never part of the parameter list.
///
/// The same declaration drives both sides because the only real difference is
/// where the value comes from: a caller answers by name, a person answers at
/// the prompt. Keeping them one type stops a command from advertising one
/// shape to the model and asking another at the crosshair.
@immutable
sealed class InputSpec<T> {
  const InputSpec({
    this.name,
    this.prompt,
    required this.type,
    this.description = '',
    this.required = true,
    this.emptyPolicy = InputEmptyPolicy.invalid,
    this.presentation,
    this.validator,
    this.paramTypes = const {},
    this.defaultValue,
  });

  /// Public parameter name, or null for a prompt that is not a parameter.
  final String? name;

  /// Prompt used when [presentation] is absent.
  ///
  /// Declarations keep [description] for the schema and this for the human
  /// wording; extension headers use the same text for both.
  final String? prompt;

  /// Wire type advertised to scripts, AI and MCP.
  final ParamType type;

  /// Stable explanation used by help and schemas.
  final String description;

  /// Whether a caller must supply this value.
  ///
  /// Interactive emptiness is [emptyPolicy]. The two usually agree, but an
  /// extension may advertise an optional parameter while still prompting for
  /// it, so they stay separate.
  final bool required;

  /// How an empty answer is treated at the prompt.
  final InputEmptyPolicy emptyPolicy;

  /// Stable display for the guide HUD.
  ///
  /// A named declaration may omit it; the runtime prompt always sets it.
  final InputPresentation? presentation;

  /// Text, number or name validation. Selection and pointer steps validate
  /// through their own state.
  final InputValidator<T>? validator;

  /// Parameter types a non-interactive caller may use when [name] is absent.
  final Set<ParamType> paramTypes;

  /// Default shown at the prompt and used by a schema call.
  final T? defaultValue;

  /// Prompt and placeholder for a declaration without [presentation].
  String get _fallbackPrompt => prompt ?? 'Specify ${name ?? 'value'}:';

  /// What the guide HUD shows for this step.
  InputPresentation get effectivePresentation =>
      presentation ??
      InputPresentation(action: _fallbackPrompt, placeholder: _fallbackPrompt);

  /// One-line prompt for help and the extension bridge.
  String get effectivePrompt => presentation?.action ?? _fallbackPrompt;

  /// Enum values advertised for a choice, or empty for every other type.
  List<String> get schemaOptions => const [];

  /// Lower bound for a numeric type.
  num? get min => null;

  /// Upper bound for a numeric type.
  num? get max => null;

  /// Builds the right spec for a type that is only known at runtime.
  ///
  /// Extension headers, plugin bridges and tool adapters read a `ParamType` from
  /// text or JSON. The factory lives on the sealed family so every host gets the
  /// same construction rules instead of repeating the switch.
  static InputSpec<Object?> fromType(
    ParamType type, {
    String? name,
    String? prompt,
    String description = '',
    bool required = true,
    Object? defaultValue,
    List<String> options = const [],
    num? min,
    num? max,
  }) {
    switch (type) {
      case ParamType.text:
      case ParamType.layer:
      case ParamType.block:
        return TextInputSpec(
          name: name,
          prompt: prompt,
          type: type,
          description: description,
          required: required,
          defaultValue: defaultValue?.toString(),
        );
      case ParamType.choice:
        if (options.isEmpty) {
          // An extension header has no syntax for listing options, so a bare
          // choice is a free-text prompt rather than an unanswerable menu.
          return TextInputSpec(
            name: name,
            prompt: prompt,
            type: type,
            description: description,
            required: required,
            defaultValue: defaultValue?.toString(),
          );
        }
        return KeywordInputSpec(
          name: name,
          prompt: prompt,
          description: description,
          required: required,
          options: options,
          defaultOption: defaultValue?.toString(),
        );
      case ParamType.boolean:
        return ConfirmInputSpec(
          name: name,
          prompt: prompt,
          description: description,
          required: required,
          defaultValue: defaultValue is bool ? defaultValue : null,
        );
      case ParamType.point:
        return PointInputSpec(
          name: name,
          prompt: prompt,
          description: description,
          required: required,
          defaultValue: defaultValue is Vec2 ? defaultValue : null,
        );
      case ParamType.entity:
        return EntityInputSpec(
          name: name,
          prompt: prompt,
          description: description,
          required: required,
          defaultValue: defaultValue is num ? defaultValue.toInt() : null,
        );
      case ParamType.selection:
        return SelectionInputSpec(
          name: name,
          prompt: prompt,
          description: description,
          required: required,
          defaultValue: defaultValue is List<int> ? defaultValue : null,
        );
      case ParamType.number:
        return NumberInputSpec(
          name: name,
          prompt: prompt,
          description: description,
          required: required,
          defaultValue: defaultValue is num ? defaultValue.toDouble() : null,
          min: min,
          max: max,
        );
      case ParamType.integer:
        return IntegerInputSpec(
          name: name,
          prompt: prompt,
          description: description,
          required: required,
          defaultValue: defaultValue is num ? defaultValue.toInt() : null,
          min: min,
          max: max,
        );
      case ParamType.distance:
        return DistanceInputSpec(
          name: name,
          prompt: prompt,
          description: description,
          required: required,
          defaultValue: defaultValue is num ? defaultValue.toDouble() : null,
          min: min,
          max: max,
        );
      case ParamType.angle:
        return AngleInputSpec(
          name: name,
          prompt: prompt,
          description: description,
          required: required,
          defaultValue: defaultValue is num ? defaultValue.toDouble() : null,
          min: min,
          max: max,
        );
      case ParamType.points:
        return PointRunInputSpec(
          name: name,
          prompt: prompt,
          description: description,
          required: required,
          defaultValue: defaultValue is List<Vec2> ? defaultValue : null,
        );
      case ParamType.json:
        return JsonInputSpec(
          name: name,
          prompt: prompt,
          description: description,
          required: required,
          defaultValue: defaultValue,
        );
    }
  }

  /// Applies [validator] to a resolved [value], returning null when rejected.
  ///
  /// An interactive host uses this so a bad answer re-prompts instead of
  /// ending the command.
  T? tryValidate(T? value) {
    if (value == null) return null;
    final validator = this.validator;
    if (validator == null) return value;
    final result = validator(value is String ? value : '$value');
    return result.canAccept ? result.value : null;
  }

  /// Applies [validator] to [value] and throws when rejected.
  ///
  /// Non-interactive hosts use this so AI, MCP and scripts reject the same
  /// values a person would have to correct at the prompt.
  T validate(T value) {
    final validator = this.validator;
    if (validator == null) return value;
    final result = validator(value is String ? value : '$value');
    if (result.canAccept && result.value != null) return result.value as T;
    throw CommandCancelled(
      result.error ?? 'Invalid value for ${effectivePresentation.action}',
    );
  }

  /// Description line shared by every schema fragment.
  String get _schemaDescription =>
      description.isEmpty ? (name ?? 'value') : description;

  /// Wire shape for this input, without the leading description.
  ///
  /// Each concrete spec owns its own shape, so a new input type cannot
  /// silently advertise another type's JSON Schema.
  Map<String, Object?> get _schemaFields;

  /// The JSON Schema fragment advertised to the language model.
  Map<String, Object?> toJsonSchema() => {
    'description': _schemaDescription,
    ..._schemaFields,
  };

  /// JSON Schema object for a whole parameter list.
  ///
  /// This is the shape `CommandDescriptor` and the operations catalog both
  /// advertise, so a command and its CLI/MCP view cannot drift apart.
  static Map<String, Object?> schemaFor(Iterable<CommandParam> params) => {
    'type': 'object',
    'properties': {
      for (final param in params)
        if (param.name case final name?) name: param.toJsonSchema(),
    },
    'required': [
      for (final param in params)
        if (param.required) ?param.name,
    ],
  };

  /// Parameter rows used by descriptor JSON and help output.
  static List<Map<String, Object?>> rowsFor(Iterable<CommandParam> params) => [
    for (final param in params)
      if (param.name != null) param.toParamJson(),
  ];

  @override
  String toString() =>
      '${name ?? runtimeType}: ${type.name}${required ? '' : '?'}';

  /// The parameter row used by descriptor JSON.
  Map<String, Object?> toParamJson() => {
    'name': name,
    'type': type.name,
    'required': required,
    if (description.isNotEmpty) 'description': description,
    if (schemaOptions.isNotEmpty) 'options': schemaOptions,
  };
}

/// One parameter of a command.
///
/// Named specs are read-only here; `ask` takes the precise subclass so the
/// value type stays checked.
typedef CommandParam = InputSpec<Object?>;

/// Declarative filter for a selection step.
///
/// A command says what it can accept instead of passing a predicate that
/// reaches into the document. The session layer turns it into the pointer
/// tool's filter.
@immutable
class SelectionFilter {
  const SelectionFilter({this.kinds, this.layers});

  /// Entity kinds allowed. Null accepts every kind.
  final Set<EntityKind>? kinds;

  /// Layer names allowed. Null accepts every layer.
  final Set<String>? layers;

  bool matches(CadEntity entity) {
    final kinds = this.kinds;
    if (kinds != null && !kinds.contains(entity.kind)) return false;
    final layers = this.layers;
    if (layers != null && !layers.contains(entity.props.layer)) return false;
    return true;
  }
}

/// A resolved argument map with typed accessors.
///
/// Values arrive from three places (interactive prompts, the command line, a
/// JSON tool call), so a single lenient decoder keeps command implementations
/// free of parsing noise.
class CommandArgs {
  CommandArgs(Map<String, Object?> values)
    : _values = Map<String, Object?>.from(values);

  CommandArgs.empty() : _values = {};

  final Map<String, Object?> _values;
  final Set<String> _consumed = {};

  /// Whether a command already answered [name].
  ///
  /// The context and input share one [CommandArgs], so a value resolved through
  /// either side is not offered again to the next prompt.
  bool isConsumed(String name) => _consumed.contains(name);

  void consume(String name) => _consumed.add(name);

  Map<String, Object?> get raw => Map.unmodifiable(_values);
  bool get isEmpty => _values.isEmpty;
  bool get isNotEmpty => _values.isNotEmpty;

  bool has(String name) => _values[name] != null;

  void set(String name, Object? value) => _values[name] = value;

  Object? operator [](String name) => _values[name];

  String? text(String name) {
    final value = _values[name];
    if (value == null) return null;
    return value is String ? value : value.toString();
  }

  double? number(String name) {
    final value = _values[name];
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.trim());
    return null;
  }

  int? integer(String name) {
    final value = _values[name];
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  bool? boolean(String name) {
    final value = _values[name];
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final normalized = value.trim().toLowerCase();
      if (const {'y', 'yes', 'true', '1', 'on'}.contains(normalized)) {
        return true;
      }
      if (const {'n', 'no', 'false', '0', 'off'}.contains(normalized)) {
        return false;
      }
    }
    return null;
  }

  /// Accepts `[x, y]`, `{'x': .., 'y': ..}` or a `"x,y"` string.
  Vec2? point(String name) {
    final value = _values[name];
    return parsePoint(value);
  }

  /// Leftover-safe vertex list: array, JSON string, wrapped map, or flat pairs.
  List<Vec2> points(String name) {
    final value = _values[name] ?? _values['vertices'];
    return parsePoints(value);
  }

  /// Accepts a list of ids, a single id, or a comma separated string.
  List<int>? ids(String name) {
    final value = _values[name];
    if (value == null) return null;
    if (value is int) return [value];
    if (value is List) {
      return [
        for (final item in value)
          if (item is num)
            item.toInt()
          else if (item is String && int.tryParse(item) != null)
            int.parse(item),
      ];
    }
    if (value is String) {
      final parts = value.split(RegExp(r'[,\s]+')).where((p) => p.isNotEmpty);
      final parsed = [for (final part in parts) ?int.tryParse(part)];
      return parsed.isEmpty ? null : parsed;
    }
    return null;
  }

  Map<String, Object?>? object(String name) {
    final value = _values[name];
    return value is Map<String, Object?> ? value : null;
  }

  static Vec2? parsePoint(Object? value) {
    if (value == null) return null;
    if (value is Vec2) return value;
    if (value is List && value.length >= 2) {
      final x = value[0];
      final y = value[1];
      if (x is num && y is num) return Vec2(x.toDouble(), y.toDouble());
      if (x is String && y is String) {
        final px = double.tryParse(x);
        final py = double.tryParse(y);
        if (px != null && py != null) return Vec2(px, py);
      }
    }
    if (value is Map) {
      final x = value['x'];
      final y = value['y'];
      if (x is num && y is num) return Vec2(x.toDouble(), y.toDouble());
    }
    if (value is String) {
      final parts = value.split(',');
      if (parts.length >= 2) {
        final x = double.tryParse(parts[0].trim());
        final y = double.tryParse(parts[1].trim());
        if (x != null && y != null) return Vec2(x, y);
      }
    }
    return null;
  }

  /// Leftover vertex payloads must not collapse to an empty list silently.
  ///
  /// Models often send a JSON string, a `{points: ...}` wrapper, a map keyed
  /// by index, or a flat `[x1, y1, x2, y2]` list. Those still have to become
  /// vertices. An unreadable leftover stays empty so the command can fail
  /// with a shape the model can correct.
  static List<Vec2> parsePoints(Object? value) {
    if (value == null) return const [];
    if (value is String) {
      final trimmed = value.trim();
      if (trimmed.isEmpty) return const [];
      try {
        return parsePoints(jsonDecode(trimmed));
      } catch (_) {
        final pairs = [
          for (final part in trimmed.split(RegExp(r'[;\s]+')))
            if (part.contains(',')) ?parsePoint(part),
        ];
        return pairs;
      }
    }
    if (value is Map) {
      final nested = value['points'] ?? value['vertices'];
      if (nested != null && !identical(nested, value)) {
        return parsePoints(nested);
      }
      final keys = value.keys.map((key) => '$key').toList()..sort();
      return [for (final key in keys) ?parsePoint(value[key])];
    }
    if (value is! List) return const [];
    final asPoints = [for (final item in value) ?parsePoint(item)];
    if (asPoints.length >= 2) return asPoints;
    if (value.length >= 4) {
      final flat = <Vec2>[];
      for (var i = 0; i + 1 < value.length; i += 2) {
        final point = parsePoint([value[i], value[i + 1]]);
        if (point != null) flat.add(point);
      }
      if (flat.length >= 2) return flat;
    }
    return asPoints;
  }

  @override
  String toString() => 'CommandArgs($_values)';
}

/// Resolves an AutoCAD-style keyword: exact match, then unique prefix.
///
/// Used by both the headless and interactive hosts so a keyword prompt behaves
/// the same however the value arrives.
String? matchInputKeyword(String input, List<String> options) {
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

/// One option offered by an input, such as a keyword or a small enumeration.
@immutable
class InputOption {
  const InputOption(this.value, {this.label, this.isDefault = false});

  /// The value the command receives.
  final String value;

  /// Optional display label. Falls back to [value] when null.
  final String? label;

  /// Whether this option is the safe default for an empty Enter.
  final bool isDefault;
}

/// Stable display information for one command input.
///
/// This is what the guide HUD and the command hub render. It deliberately
/// carries no mutable state: typing, validation and candidates live in
/// `InputState`.
@immutable
class InputPresentation {
  const InputPresentation({
    required this.action,
    this.guidance,
    required this.placeholder,
    this.options = const [],
    this.unit,
    this.defaultLabel,
  });

  /// The current step, for example "Specify center point".
  final String action;

  /// Optional second line explaining how to answer.
  final String? guidance;

  /// The command hub hint, for example "coordinate or click".
  final String placeholder;

  /// Keywords or small choices offered as buttons.
  final List<InputOption> options;

  /// Unit shown beside a numeric input.
  final String? unit;

  /// Default value shown beside a prompt, without being part of the answer.
  final String? defaultLabel;
}

/// One row in a name or reference candidate list.
@immutable
class InputCandidate {
  const InputCandidate({
    required this.value,
    required this.label,
    this.detail,
    this.current = false,
  });

  /// The value handed back to the command.
  final String value;

  /// The text shown in the list.
  final String label;

  /// Optional secondary text, such as the current layer.
  final String? detail;

  /// Whether this is the current value, shown pinned at the top.
  final bool current;
}

/// A source of candidates for an existing-name input.
@immutable
class InputCandidates {
  const InputCandidates({
    required this.source,
    this.allowFreeText = false,
    this.initial,
    this.emptyLabel,
  });

  /// Resolves the candidates. The list is rebuilt on every input change so it
  /// always reflects the current drawing.
  final List<InputCandidate> Function() source;

  /// Whether a value outside the list may be submitted.
  final bool allowFreeText;

  /// A starting value for the field, usually derived from the current
  /// selection.
  ///
  /// A prefilled value does not skip the step: Enter still confirms it. Null
  /// leaves the field empty, which is what a destructive command should do
  /// when nothing is selected.
  final String? Function()? initial;

  /// Text for a list with no rows because the drawing has none, for example
  /// "This drawing has no blocks".
  ///
  /// Null uses the generic no-match line, which is right when a query simply
  /// filters every row out.
  final String? emptyLabel;

  String? get initialValue => initial?.call();

  /// Best match for [raw]: exact, then prefix, then substring.
  ///
  /// The caller decides what to do when nothing matches, for example keeping
  /// the typed text as a new name.
  InputCandidate? match(String raw) {
    final needle = raw.trim().toLowerCase();
    if (needle.isEmpty) return null;
    InputCandidate? prefix;
    InputCandidate? contains;
    for (final candidate in source()) {
      final label = candidate.label.toLowerCase();
      final value = candidate.value.toLowerCase();
      if (label == needle || value == needle) return candidate;
      if (prefix == null &&
          (label.startsWith(needle) || value.startsWith(needle))) {
        prefix = candidate;
      } else if (contains == null &&
          (label.contains(needle) || value.contains(needle))) {
        contains = candidate;
      }
    }
    return prefix ?? contains;
  }

  /// Candidates for [query], exact matches first and the current value pinned
  /// within each group.
  List<InputCandidate> filtered(String query) {
    final all = source();
    if (all.isEmpty) return const [];
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return _currentFirst(all);
    final exact = <InputCandidate>[];
    final prefix = <InputCandidate>[];
    final contains = <InputCandidate>[];
    for (final candidate in all) {
      final label = candidate.label.toLowerCase();
      final value = candidate.value.toLowerCase();
      if (label == needle || value == needle) {
        exact.add(candidate);
      } else if (label.startsWith(needle) || value.startsWith(needle)) {
        prefix.add(candidate);
      } else if (label.contains(needle) || value.contains(needle)) {
        contains.add(candidate);
      }
    }
    return [
      ..._currentFirst(exact),
      ..._currentFirst(prefix),
      ..._currentFirst(contains),
    ];
  }

  static List<InputCandidate> _currentFirst(List<InputCandidate> items) => [
    for (final candidate in items)
      if (candidate.current) candidate,
    for (final candidate in items)
      if (!candidate.current) candidate,
  ];
}

/// The result of validating one raw input string.
///
/// A rejected input carries the message shown inside the command hub. It is
/// not part of the text the user typed, so it is never copied or submitted.
@immutable
class InputValidation<T> {
  const InputValidation.accept(this.value) : error = null;
  const InputValidation.reject(this.error) : value = null;

  final T? value;
  final String? error;

  bool get canAccept => error == null && value != null;
}

/// Validates raw text for one input spec.
typedef InputValidator<T> = InputValidation<T> Function(String raw);

/// Supplies command input.
///
/// A command written once against this interface works in all three entry
/// points: interactively at the crosshair, non-interactively from a script or
/// plugin, and as an AI tool call. The implementation decides where a value
/// comes from; the command never knows the difference.
abstract class CommandInput {
  const CommandInput();

  /// Whether prompts can actually reach a user. AI and script callers report
  /// false, which lets a command choose a sensible non-interactive path
  /// instead of hanging.
  bool get isInteractive;

  /// True when a missing prompt may be redirected to the crosshair.
  ///
  /// Scripted and plugin callers stay false so an unanswered vertex is an
  /// error. An AI host that can hand a prompt to the person reports true
  /// without becoming [isInteractive] until the person actually takes over.
  bool get canHandOff => false;

  /// Set when the run was cancelled; long loops should poll it.
  bool get isCancelled;

  /// Resolves one typed input requirement.
  ///
  /// This is the single primitive behind [CommandInputPrompts]. A scripted
  /// host answers from arguments, an interactive host opens an input session,
  /// and a fallback host hands the prompt to the person when needed.
  Future<T?> ask<T>(InputSpec<T> spec);

  /// Answers prompts from an up-front argument map.
  ///
  /// This is the non-interactive host used by scripts, AI calls and tests. The
  /// implementation stays private; callers only see [CommandInput].
  factory CommandInput.fromArgs({
    required CommandArgs args,
    required List<CommandParam> params,
    SelectionSet? selection,
    void Function(String message)? log,
  }) = _ArgsCommandInput;

  /// Abandons the run. Hosts that cannot cancel do nothing.
  void cancel() {}

  /// Lines this input would have written, for tests and tool transcripts.
  List<String> get transcript => const [];

  /// The last point the user picked, including a selection click.
  ///
  /// Commands such as TTR use this as the side hint; scripted callers leave it
  /// null and fall back to the entity itself.
  Vec2? get lastPick;

  /// Writes a line to the command history pane.
  void write(String message);

  /// Updates the transient status line without adding history.
  void status(String message);

  /// Installs live feedback for the prompts that follow.
  ///
  /// The builder is called with the resolved cursor position on every pointer
  /// move, which is what lets a command show the rectangle it is about to draw
  /// while still being written as a straight-line script. Non-interactive hosts
  /// ignore it, so a command needs no branch for the AI or scripting case.
  void setPreview(PreviewBuilder? builder) {}

  /// Extra points to mark, typically the vertices collected so far.
  void setMarkers(List<Vec2> points) {}
}

/// Convenience prompts built on [CommandInput.ask].
///
/// A host only has to answer [CommandInput.ask] and expose the session state;
/// these helpers keep the interactive, scripted and fallback hosts from growing
/// three copies of the same parameter rules. The spec owns the presentation,
/// default and validation rules, so adding an input type does not touch a host.
extension CommandInputPrompts on CommandInput {
  Future<Vec2> point(String message, {Vec2? basePoint, String? name}) async {
    final value = await ask(
      PointInputSpec.prompt(message, name: name, basePoint: basePoint),
    );
    if (value == null) throw const CommandCancelled();
    return value;
  }

  Future<Vec2?> pointOrNull(String message, {Vec2? basePoint, String? name}) =>
      ask(
        PointInputSpec.prompt(
          message,
          name: name,
          basePoint: basePoint,
          emptyPolicy: InputEmptyPolicy.finish,
        ),
      );

  Future<PointOrKeyword?> pointOrKeyword(
    String message, {
    Vec2? basePoint,
    List<String> keywords = const [],
    String? name,
  }) => ask(
    PointOrKeywordInputSpec.prompt(
      message,
      name: name,
      basePoint: basePoint,
      keywords: keywords,
    ),
  );

  Future<double> distance(
    String message, {
    Vec2? basePoint,
    String? name,
  }) async {
    final value = await ask(
      DistanceInputSpec.prompt(message, name: name, basePoint: basePoint),
    );
    if (value == null) throw const CommandCancelled();
    return value;
  }

  Future<double> angle(String message, {Vec2? basePoint, String? name}) async {
    final value = await ask(
      AngleInputSpec.prompt(message, name: name, basePoint: basePoint),
    );
    if (value == null) throw const CommandCancelled();
    return value;
  }

  Future<double> number(
    String message, {
    double? defaultValue,
    String? name,
  }) async {
    final value = await ask(
      NumberInputSpec.prompt(message, name: name, defaultValue: defaultValue),
    );
    if (value == null) throw const CommandCancelled();
    return value;
  }

  Future<int> integer(String message, {int? defaultValue, String? name}) async {
    final value = await ask(
      IntegerInputSpec.prompt(message, name: name, defaultValue: defaultValue),
    );
    if (value == null) throw const CommandCancelled();
    return value;
  }

  Future<String> text(
    String message, {
    String? defaultValue,
    InputNameMode nameMode = InputNameMode.free,
    InputCandidates? candidates,
    InputValidator<String>? validator,
    String? name,
  }) async {
    final value = await ask(
      TextInputSpec.prompt(
        message,
        name: name,
        defaultValue: defaultValue,
        nameMode: nameMode,
        candidates: candidates,
        validator: validator,
      ),
    );
    if (value == null) throw const CommandCancelled();
    return value;
  }

  Future<String> keyword(
    String message,
    List<String> options, {
    String? defaultOption,
    String? name,
  }) async {
    final value = await ask(
      KeywordInputSpec.prompt(
        message,
        options,
        name: name,
        defaultOption: defaultOption,
      ),
    );
    if (value == null) throw const CommandCancelled();
    return value;
  }

  Future<bool> confirm(
    String message, {
    bool defaultValue = false,
    String? name,
  }) async {
    final value = await ask(
      ConfirmInputSpec.prompt(message, name: name, defaultValue: defaultValue),
    );
    return value ?? defaultValue;
  }

  Future<int> entity(
    String message, {
    SelectionFilter? filter,
    String? name,
  }) async {
    final value = await ask(
      EntityInputSpec.prompt(message, name: name, filter: filter),
    );
    if (value == null) throw const CommandCancelled();
    return value;
  }

  Future<List<int>> selection(
    String message, {
    bool useExistingSelection = true,
    bool single = false,
    String? name,
  }) async {
    final value = await ask(
      SelectionInputSpec.prompt(
        message,
        name: name,
        useExistingSelection: useExistingSelection,
        single: single,
      ),
    );
    if (value == null) throw const CommandCancelled();
    return value;
  }

  Future<Bounds2> window(String message, {String? name}) async {
    final value = await ask(WindowInputSpec.prompt(message, name: name));
    if (value == null) throw const CommandCancelled();
    return value;
  }
}
