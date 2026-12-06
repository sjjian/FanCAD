import 'package:fancad_core/fancad_core.dart';
import 'package:meta/meta.dart';

import '../param.dart';

/// The declarations behind command input: what a step wants, how it is shown,
/// which names it offers and how a value is validated.
///
/// This file holds definitions only. [CommandInput] lives in `command.dart`,
/// and the prompt implementations live in their own files, so a host can add
/// one without touching the protocol.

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

/// One input a command needs from the user.
///
/// This is a parameter requirement, not a UI prompt. It says what value the
/// command wants, how to validate it, and what the guide HUD should show.
/// [InputSession] turns it into an actual interaction.
@immutable
sealed class InputSpec<T> {
  const InputSpec({
    required this.presentation,
    this.paramTypes = const {},
    this.emptyPolicy = InputEmptyPolicy.invalid,
    this.validator,
  });

  final InputPresentation presentation;

  /// Parameter types used by non-interactive input to find the next argument.
  final Set<ParamType> paramTypes;

  final InputEmptyPolicy emptyPolicy;

  /// Text, number or name validation. Selection and pointer steps validate
  /// through their own state.
  final InputValidator<T>? validator;
}

/// Waits for one point.
class PointInputSpec extends InputSpec<Vec2> {
  const PointInputSpec({
    required super.presentation,
    super.paramTypes = const {ParamType.point},
    super.emptyPolicy,
    super.validator,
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
    required super.presentation,
    super.paramTypes = const {
      ParamType.point,
      ParamType.choice,
      ParamType.text,
    },
    super.emptyPolicy = InputEmptyPolicy.finish,
    super.validator,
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
    required super.presentation,
    super.paramTypes = const {ParamType.point},
    super.emptyPolicy = InputEmptyPolicy.finish,
    super.validator,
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
    required super.presentation,
    super.paramTypes = const {ParamType.distance, ParamType.number},
    super.emptyPolicy,
    super.validator,
    this.basePoint,
    this.preview,
    this.markers = const [],
  });

  final Vec2? basePoint;
  final PreviewBuilder? preview;
  final List<Vec2> markers;
}

/// Waits for an angle, entered in degrees on the command line.
class AngleInputSpec extends InputSpec<double> {
  const AngleInputSpec({
    required super.presentation,
    super.paramTypes = const {ParamType.angle, ParamType.number},
    super.emptyPolicy,
    super.validator,
    this.basePoint,
    this.preview,
    this.markers = const [],
  });

  final Vec2? basePoint;
  final PreviewBuilder? preview;
  final List<Vec2> markers;
}

/// Waits for a real number.
class NumberInputSpec extends InputSpec<double> {
  const NumberInputSpec({
    required super.presentation,
    super.paramTypes = const {ParamType.number, ParamType.distance},
    super.emptyPolicy,
    super.validator,
    this.defaultValue,
    this.min,
    this.max,
  });

  final double? defaultValue;
  final double? min;
  final double? max;
}

/// Waits for a whole number.
class IntegerInputSpec extends InputSpec<int> {
  const IntegerInputSpec({
    required super.presentation,
    super.paramTypes = const {ParamType.integer, ParamType.number},
    super.emptyPolicy,
    super.validator,
    this.defaultValue,
    this.min,
    this.max,
  });

  final int? defaultValue;
  final int? min;
  final int? max;
}

/// Waits for text.
class TextInputSpec extends InputSpec<String> {
  const TextInputSpec({
    required super.presentation,
    super.paramTypes = const {
      ParamType.text,
      ParamType.layer,
      ParamType.block,
      ParamType.choice,
    },
    super.emptyPolicy,
    super.validator,
    this.defaultValue,
    this.nameMode = InputNameMode.free,
    this.candidates,
  });

  final String? defaultValue;
  final InputNameMode nameMode;
  final InputCandidates? candidates;
}

/// Waits for one of [options].
class KeywordInputSpec extends InputSpec<String> {
  const KeywordInputSpec({
    required super.presentation,
    super.paramTypes = const {ParamType.choice, ParamType.text},
    super.emptyPolicy,
    super.validator,
    required this.options,
    this.defaultOption,
  });

  final List<String> options;
  final String? defaultOption;
}

/// Waits for a yes/no answer.
class ConfirmInputSpec extends InputSpec<bool> {
  const ConfirmInputSpec({
    required super.presentation,
    super.paramTypes = const {ParamType.boolean},
    super.emptyPolicy = InputEmptyPolicy.acceptDefault,
    super.validator,
    this.defaultValue = false,
  });

  final bool defaultValue;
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
    required super.presentation,
    super.paramTypes = const {ParamType.selection, ParamType.entity},
    super.emptyPolicy,
    super.validator,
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

/// Waits for a rectangular window.
class WindowInputSpec extends InputSpec<Bounds2> {
  const WindowInputSpec({
    required super.presentation,
    super.paramTypes = const {ParamType.point},
    super.emptyPolicy,
    super.validator,
    this.preview,
  });

  final PreviewBuilder? preview;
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
