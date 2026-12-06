import 'package:fancad_core/fancad_core.dart';
import 'package:meta/meta.dart';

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

  /// The JSON Schema fragment advertised to the language model.
  Map<String, Object?> toJsonSchema() {
    final schema = <String, Object?>{
      'description': description.isEmpty ? (name ?? 'value') : description,
    };
    switch (type) {
      case ParamType.text:
      case ParamType.layer:
      case ParamType.block:
        schema['type'] = 'string';
      case ParamType.number:
      case ParamType.distance:
      case ParamType.angle:
        schema['type'] = 'number';
        if (min != null) schema['minimum'] = min;
        if (max != null) schema['maximum'] = max;
      case ParamType.integer:
      case ParamType.entity:
        schema['type'] = 'integer';
      case ParamType.boolean:
        schema['type'] = 'boolean';
      case ParamType.point:
        schema['type'] = 'array';
        schema['items'] = {'type': 'number'};
        schema['minItems'] = 2;
        schema['maxItems'] = 2;
        schema['description'] =
            '${schema['description']} as [x, y] in drawing units';
      case ParamType.selection:
        schema['type'] = 'array';
        schema['items'] = {'type': 'integer'};
        schema['description'] = '${schema['description']} (entity ids)';
      case ParamType.choice:
        schema['type'] = 'string';
        schema['enum'] = schemaOptions;
      case ParamType.json:
        schema['type'] = 'object';
      case ParamType.points:
        schema['type'] = 'array';
        schema['minItems'] = 2;
        schema['items'] = {
          'type': 'array',
          'items': {'type': 'number'},
          'minItems': 2,
          'maxItems': 2,
        };
        schema['description'] =
            '${schema['description']} as [[x, y], [x, y], ...]';
    }
    return schema;
  }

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

/// Waits for one point.
class PointInputSpec extends InputSpec<Vec2> {
  const PointInputSpec({
    super.name,
    super.prompt,
    super.type = ParamType.point,
    super.description,
    super.required,
    super.emptyPolicy,
    super.presentation,
    super.validator,
    super.paramTypes = const {ParamType.point},
    super.defaultValue,
    this.basePoint,
    this.preview,
    this.markers = const [],
  });

  final Vec2? basePoint;
  final PreviewBuilder? preview;
  final List<Vec2> markers;
}

/// Waits for one point or one of [keywords].
class PointOrKeywordInputSpec extends InputSpec<PointOrKeyword> {
  const PointOrKeywordInputSpec({
    super.name,
    super.prompt,
    super.type = ParamType.point,
    super.description,
    super.required,
    super.emptyPolicy = InputEmptyPolicy.finish,
    super.presentation,
    super.validator,
    super.paramTypes = const {
      ParamType.point,
      ParamType.choice,
      ParamType.text,
    },
    super.defaultValue,
    this.basePoint,
    this.keywords = const [],
    this.preview,
    this.markers = const [],
  });

  final Vec2? basePoint;
  final List<String> keywords;
  final PreviewBuilder? preview;
  final List<Vec2> markers;
}

/// Waits for a run of points, finished by an empty Enter.
///
/// This is the continuous-point shape used by LINE, PLINE and COPY, so a
/// command can ask for the whole run instead of writing its own point loop.
class PointRunInputSpec extends InputSpec<List<Vec2>> {
  const PointRunInputSpec({
    super.name,
    super.prompt,
    super.type = ParamType.points,
    super.description,
    super.required,
    super.emptyPolicy = InputEmptyPolicy.finish,
    super.presentation,
    super.validator,
    super.paramTypes = const {ParamType.point},
    super.defaultValue,
    this.basePoint,
    this.preview,
    this.markers = const [],
    this.minPoints = 1,
    this.maxPoints,
  });

  final Vec2? basePoint;
  final PreviewBuilder? preview;
  final List<Vec2> markers;
  final int minPoints;
  final int? maxPoints;
}

/// Waits for a length, entered as a number or picked as two points.
class DistanceInputSpec extends InputSpec<double> {
  const DistanceInputSpec({
    super.name,
    super.prompt,
    super.type = ParamType.distance,
    super.description,
    super.required,
    super.emptyPolicy,
    super.presentation,
    super.validator,
    super.paramTypes = const {ParamType.distance, ParamType.number},
    super.defaultValue,
    this.basePoint,
    this.preview,
    this.markers = const [],
    this.min,
    this.max,
  });

  final Vec2? basePoint;
  final PreviewBuilder? preview;
  final List<Vec2> markers;

  @override
  final num? min;

  @override
  final num? max;
}

/// Waits for an angle, entered in degrees on the command line.
class AngleInputSpec extends InputSpec<double> {
  const AngleInputSpec({
    super.name,
    super.prompt,
    super.type = ParamType.angle,
    super.description,
    super.required,
    super.emptyPolicy,
    super.presentation,
    super.validator,
    super.paramTypes = const {ParamType.angle, ParamType.number},
    super.defaultValue,
    this.basePoint,
    this.preview,
    this.markers = const [],
    this.min,
    this.max,
  });

  final Vec2? basePoint;
  final PreviewBuilder? preview;
  final List<Vec2> markers;

  @override
  final num? min;

  @override
  final num? max;
}

/// Waits for a real number.
class NumberInputSpec extends InputSpec<double> {
  const NumberInputSpec({
    super.name,
    super.prompt,
    super.type = ParamType.number,
    super.description,
    super.required,
    super.emptyPolicy,
    super.presentation,
    super.validator,
    super.paramTypes = const {ParamType.number, ParamType.distance},
    super.defaultValue,
    this.min,
    this.max,
  });

  @override
  final num? min;

  @override
  final num? max;
}

/// Waits for a whole number.
class IntegerInputSpec extends InputSpec<int> {
  const IntegerInputSpec({
    super.name,
    super.prompt,
    super.type = ParamType.integer,
    super.description,
    super.required,
    super.emptyPolicy,
    super.presentation,
    super.validator,
    super.paramTypes = const {ParamType.integer, ParamType.number},
    super.defaultValue,
    this.min,
    this.max,
  });

  @override
  final num? min;

  @override
  final num? max;
}

/// Waits for text.
class TextInputSpec extends InputSpec<String> {
  const TextInputSpec({
    super.name,
    super.prompt,
    super.type = ParamType.text,
    super.description,
    super.required,
    super.emptyPolicy,
    super.presentation,
    super.validator,
    super.paramTypes = const {
      ParamType.text,
      ParamType.layer,
      ParamType.block,
      ParamType.choice,
    },
    super.defaultValue,
    this.nameMode = InputNameMode.free,
    this.candidates,
  });

  final InputNameMode nameMode;
  final InputCandidates? candidates;
}

/// Waits for one of [options].
class KeywordInputSpec extends InputSpec<String> {
  const KeywordInputSpec({
    String? name,
    String? prompt,
    ParamType type = ParamType.choice,
    String description = '',
    bool required = true,
    InputEmptyPolicy emptyPolicy = InputEmptyPolicy.invalid,
    InputPresentation? presentation,
    InputValidator<String>? validator,
    Set<ParamType> paramTypes = const {ParamType.choice, ParamType.text},
    required this.options,
    String? defaultOption,
  }) : super(
         name: name,
         prompt: prompt,
         type: type,
         description: description,
         required: required,
         emptyPolicy: emptyPolicy,
         presentation: presentation,
         validator: validator,
         paramTypes: paramTypes,
         defaultValue: defaultOption,
       );

  final List<String> options;

  String? get defaultOption => defaultValue;

  @override
  List<String> get schemaOptions => options;
}

/// Waits for a yes/no answer.
class ConfirmInputSpec extends InputSpec<bool> {
  const ConfirmInputSpec({
    super.name,
    super.prompt,
    super.type = ParamType.boolean,
    super.description,
    super.required,
    super.emptyPolicy = InputEmptyPolicy.acceptDefault,
    super.presentation,
    super.validator,
    super.paramTypes = const {ParamType.boolean},
    super.defaultValue = false,
  });
}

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

/// Waits for one or more selected entities.
class SelectionInputSpec extends InputSpec<List<int>> {
  const SelectionInputSpec({
    super.name,
    super.prompt,
    super.type = ParamType.selection,
    super.description,
    super.required,
    super.emptyPolicy,
    super.presentation,
    super.validator,
    super.paramTypes = const {ParamType.selection, ParamType.entity},
    super.defaultValue,
    this.mode = SelectionMode.multiple,
    this.minCount = 1,
    this.initial = SelectionInitial.keep,
    this.filter,
    this.useExistingSelection = true,
    this.autoAcceptSingleOnChange = true,
  });

  final SelectionMode mode;
  final int minCount;
  final SelectionInitial initial;
  final SelectionFilter? filter;

  /// Whether a non-interactive run may answer from the live selection.
  ///
  /// An interactive run always shows the step, with [initial] deciding whether
  /// the current selection is its starting value. Scripts and AI calls also
  /// accept explicit ids before this fallback.
  final bool useExistingSelection;

  /// Whether a single pick accepts immediately.
  ///
  /// A preselection that already contains one object still waits for Enter;
  /// only a selection change after the step starts auto-accepts.
  final bool autoAcceptSingleOnChange;
}

/// Waits for one entity id.
class EntityInputSpec extends InputSpec<int> {
  const EntityInputSpec({
    super.name,
    super.prompt,
    super.type = ParamType.entity,
    super.description,
    super.required,
    super.emptyPolicy,
    super.presentation,
    super.validator,
    super.paramTypes = const {ParamType.entity},
    super.defaultValue,
    this.filter,
  });

  final SelectionFilter? filter;
}

/// Waits for a rectangular window.
class WindowInputSpec extends InputSpec<Bounds2> {
  const WindowInputSpec({
    super.name,
    super.prompt,
    super.type = ParamType.points,
    super.description,
    super.required,
    super.emptyPolicy,
    super.presentation,
    super.validator,
    super.paramTypes = const {ParamType.point},
    super.defaultValue,
    this.preview,
  });

  final PreviewBuilder? preview;
}

/// Carries a structured JSON value for plugins.
///
/// This type is schema-only: callers supply it as a parameter, and an
/// interactive run never has a text prompt for it.
class JsonInputSpec extends InputSpec<Object?> {
  const JsonInputSpec({
    super.name,
    super.prompt,
    super.type = ParamType.json,
    super.description,
    super.required,
    super.emptyPolicy,
    super.presentation,
    super.validator,
    super.paramTypes = const {ParamType.json},
    super.defaultValue,
  });
}

/// Builds the right spec for a type that is only known at runtime.
///
/// Extension headers, plugin bridges and tool adapters read a `ParamType` from
/// text or JSON; this keeps that one switch in the protocol package instead of
/// repeating it in every host.
InputSpec<Object?> inputSpecForType(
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
