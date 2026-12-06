import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:meta/meta.dart';

part 'command_interaction.freezed.dart';

/// How the command line should tell the user to answer one interaction.
enum CommandPromptKind {
  /// Click the drawing or type a coordinate.
  point,

  /// Click the drawing or type a number. Distance and angle.
  measure,

  /// Type text and press Enter. Names, tags, prompts.
  text,

  /// Type a number. The drawing is not an answer.
  number,

  /// Select objects, or type ids.
  selection,

  /// Pick one of the offered keywords, or type it.
  choice,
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
@immutable
class PointOrKeyword {
  const PointOrKeyword.point(this.point) : keyword = null;
  const PointOrKeyword.keyword(this.keyword) : point = null;

  final Vec2? point;
  final String? keyword;

  bool get isPoint => point != null;
}

/// Declarative filter for a selection step.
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
  /// selection. A prefilled value does not skip the step: Enter confirms it.
  final String? Function()? initial;

  /// Text for a list with no rows because the drawing has none.
  final String? emptyLabel;

  String? get initialValue => initial?.call();

  /// Best match for [raw]: exact, then prefix, then substring.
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
@immutable
class InputValidation<T> {
  const InputValidation.accept(this.value) : error = null;
  const InputValidation.reject(this.error) : value = null;

  final T? value;
  final String? error;

  bool get canAccept => error == null && value != null;
}

/// Validates raw text for one input.
typedef InputValidator<T> = InputValidation<T> Function(String raw);

/// Resolves an AutoCAD-style keyword: exact match, then unique prefix.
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


/// The part of an interaction every step shares.
@freezed
abstract class InteractionHeader with _$InteractionHeader {
  const factory InteractionHeader({
    required String tabId,
    required String commandId,
    required InputDecl step,
    required CommandRun values,
    required String prompt,
    @Default([]) List<String> options,
    String? error,
  }) = _InteractionHeader;
}

/// The state one interaction step renders from.
///
/// The notifier owns it; the hub, guide and canvas only read slices and send
/// events back.
@freezed
sealed class InteractionModel with _$InteractionModel {
  const factory InteractionModel.text({
    required InteractionHeader header,
    @Default('') String text,
    String? defaultValue,
    InputCandidates? candidates,
    @Default(true) bool canAccept,
  }) = TextInteractionModel;

  const factory InteractionModel.number({
    required InteractionHeader header,
    @Default('') String text,
    double? defaultValue,
    @Default(true) bool canAccept,
  }) = NumberInteractionModel;

  const factory InteractionModel.integer({
    required InteractionHeader header,
    @Default('') String text,
    int? defaultValue,
    @Default(true) bool canAccept,
  }) = IntegerInteractionModel;

  const factory InteractionModel.keyword({
    required InteractionHeader header,
    @Default('') String text,
    String? defaultValue,
    @Default(true) bool canAccept,
  }) = KeywordInteractionModel;

  const factory InteractionModel.confirm({
    required InteractionHeader header,
    @Default('') String text,
    bool? defaultValue,
    @Default(true) bool canAccept,
  }) = ConfirmInteractionModel;

  const factory InteractionModel.point({
    required InteractionHeader header,
    Vec2? anchor,
    Vec2? lastPick,
    @Default([]) List<Vec2> markers,
    @Default(false) bool finishable,
  }) = PointInteractionModel;

  const factory InteractionModel.distance({
    required InteractionHeader header,
    Vec2? anchor,
    Vec2? lastPick,
    @Default([]) List<Vec2> markers,
  }) = DistanceInteractionModel;

  const factory InteractionModel.angle({
    required InteractionHeader header,
    Vec2? anchor,
    Vec2? lastPick,
    @Default([]) List<Vec2> markers,
  }) = AngleInteractionModel;

  const factory InteractionModel.selection({
    required InteractionHeader header,
    @Default(0) int count,
    @Default(1) int minCount,
    @Default(false) bool canAccept,
    @Default(false) bool single,
    @Default([]) List<int> ids,
  }) = SelectionInteractionModel;

  const factory InteractionModel.window({
    required InteractionHeader header,
    Vec2? first,
  }) = WindowInteractionModel;

  const factory InteractionModel.pointRun({
    required InteractionHeader header,
    @Default([]) List<Vec2> points,
    @Default(false) bool closed,
    @Default(false) bool canClose,
    @Default(false) bool canFinish,
    @Default(false) bool closeable,
    @Default('Undo') String undoLabel,
    @Default('Close') String closeLabel,
    @Default('Finish') String finishLabel,
  }) = PointRunInteractionModel;
}

/// The header of any interaction, or null when idle.
InteractionHeader? interactionHeaderOf(InteractionModel? model) =>
    switch (model) {
      null => null,
      TextInteractionModel(:final header) => header,
      NumberInteractionModel(:final header) => header,
      IntegerInteractionModel(:final header) => header,
      KeywordInteractionModel(:final header) => header,
      ConfirmInteractionModel(:final header) => header,
      PointInteractionModel(:final header) => header,
      DistanceInteractionModel(:final header) => header,
      AngleInteractionModel(:final header) => header,
      SelectionInteractionModel(:final header) => header,
      WindowInteractionModel(:final header) => header,
      PointRunInteractionModel(:final header) => header,
    };

/// Replaces the header of any interaction.
InteractionModel withInteractionHeader(
  InteractionModel model,
  InteractionHeader header,
) => switch (model) {
  TextInteractionModel() => model.copyWith(header: header),
  NumberInteractionModel() => model.copyWith(header: header),
  IntegerInteractionModel() => model.copyWith(header: header),
  KeywordInteractionModel() => model.copyWith(header: header),
  ConfirmInteractionModel() => model.copyWith(header: header),
  PointInteractionModel() => model.copyWith(header: header),
  DistanceInteractionModel() => model.copyWith(header: header),
  AngleInteractionModel() => model.copyWith(header: header),
  SelectionInteractionModel() => model.copyWith(header: header),
  WindowInteractionModel() => model.copyWith(header: header),
  PointRunInteractionModel() => model.copyWith(header: header),
};


/// The keywords the guide offers for the current state.
List<String> interactionOptions(InteractionModel model) => switch (model) {
  PointRunInteractionModel(
    :final points,
    :final canClose,
    :final canFinish,
    :final undoLabel,
    :final closeLabel,
    :final finishLabel,
  ) =>
    [
      if (points.isNotEmpty) undoLabel,
      if (canClose) closeLabel,
      if (canFinish) finishLabel,
    ],
  _ => model.header.options,
};
