import 'package:meta/meta.dart';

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
