import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:meta/meta.dart';

/// Whether a selection step accepts one object or many.
enum SelectionMode { single, multiple }

/// How a selection step seeds the canvas selection.
enum SelectionInitial {
  /// Keep the current selection as the starting value.
  keep,

  /// Clear the canvas selection when the step starts.
  clear,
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

/// A point pick that can also accept a keyword at the same prompt.
@immutable
class PointOrKeyword {
  const PointOrKeyword.point(this.point) : keyword = null;
  const PointOrKeyword.keyword(this.keyword) : point = null;

  final Vec2? point;
  final String? keyword;

  bool get isPoint => point != null;
}

/// What the hub and guide show for one declared input.
@immutable
class CommandInputView {
  const CommandInputView({
    required this.decl,
    this.text = '',
    this.error,
    this.canAccept = true,
    this.candidates = const [],
    this.candidatesOpen = false,
    this.highlighted = 0,
    this.emptyLabel,
  });

  final InputDecl decl;
  final String text;
  final String? error;
  final bool canAccept;
  final List<InputCandidate> candidates;
  final bool candidatesOpen;
  final int highlighted;
  final String? emptyLabel;

  InputCandidate? get highlightedCandidate =>
      candidates.isEmpty ? null : candidates[highlighted];

  CommandInputView copyWith({
    String? text,
    String? error,
    bool? canAccept,
    List<InputCandidate>? candidates,
    bool? candidatesOpen,
    int? highlighted,
    String? emptyLabel,
  }) => CommandInputView(
    decl: decl,
    text: text ?? this.text,
    error: error ?? this.error,
    canAccept: canAccept ?? this.canAccept,
    candidates: candidates ?? this.candidates,
    candidatesOpen: candidatesOpen ?? this.candidatesOpen,
    highlighted: highlighted ?? this.highlighted,
    emptyLabel: emptyLabel ?? this.emptyLabel,
  );
}

/// A screen adapter that owns the text field while it is active.
///
/// Most commands let the hub call `CommandSession.add` directly. A command
/// whose loop spans several declared inputs, such as LINE, registers a sink on
/// its tab so the same field can feed its local collection. The sink is UI
/// state, not command state: the service still receives one final
/// `CommandStep`.
abstract interface class CommandTextSink {
  /// Whether typed text belongs to this adapter.
  bool get acceptsText;

  /// Whether Enter with no text finishes the adapter's local run.
  bool get canFinish;

  /// Submits one typed answer. Returns an error message, or null on success.
  Future<String?> submitText(String raw);

  /// Finishes the local run, as Enter on an empty field does.
  void finish();

  /// Drops the last locally collected value, as Backspace does.
  bool undo();

  /// Abandons the local run and cancels the command.
  void cancel();
}
