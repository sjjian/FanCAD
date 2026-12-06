import 'package:meta/meta.dart';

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
