import 'package:fancad_command/fancad_command.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'input_state.freezed.dart';

/// What the command hub needs from the current prompt.
///
/// The text field still owns the characters. This carries the decisions that
/// change as the user types: whether Enter may appear, which error belongs
/// under the field, and which existing-name candidate is highlighted.
@freezed
sealed class InputStateModel with _$InputStateModel {
  const factory InputStateModel({
    @Default('') String text,
    String? error,
    @Default(false) bool canAccept,
    @Default(false) bool hasCandidateSource,
    @Default(<InputCandidate>[]) List<InputCandidate> candidates,
    @Default(false) bool candidatesOpen,
    @Default(0) int highlighted,
    @Default(true) bool allowFreeText,
    String? emptyLabel,
  }) = _InputStateModel;

  const InputStateModel._();

  bool get hasError => error != null;

  InputCandidate? get highlightedCandidate {
    if (!candidatesOpen || candidates.isEmpty) return null;
    return candidates[highlighted.clamp(0, candidates.length - 1)];
  }
}
