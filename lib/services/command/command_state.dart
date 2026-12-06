import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'command_state.freezed.dart';

/// The prompt a running command is waiting on.
@freezed
abstract class CommandPromptView with _$CommandPromptView {
  const factory CommandPromptView({
    required String message,
    @Default(<String>[]) List<String> keywords,
    @Default(false) bool allowEmpty,

    /// The prompt can be ended with no value, as when a continuous point
    /// command is finished without supplying another point.
    @Default(false) bool allowFinish,
    @Default(CommandPromptKind.point) CommandPromptKind kind,
  }) = _CommandPromptView;
}

/// Live text, candidates and acceptance for the current prompt.
@freezed
abstract class CommandInputView with _$CommandInputView {
  const factory CommandInputView({
    @Default('') String text,
    String? error,
    @Default(false) bool canAccept,
    @Default(false) bool hasCandidateSource,
    @Default(<InputCandidate>[]) List<InputCandidate> candidates,
    @Default(false) bool candidatesOpen,
    @Default(0) int highlighted,
    @Default(true) bool allowFreeText,
    String? emptyLabel,
  }) = _CommandInputView;

  const CommandInputView._();

  bool get hasError => error != null;

  InputCandidate? get highlightedCandidate {
    if (!candidatesOpen || candidates.isEmpty) return null;
    return candidates[highlighted.clamp(0, candidates.length - 1)];
  }
}

/// How many objects a selection prompt has and whether Enter can accept them.
@freezed
abstract class CommandSelectionView with _$CommandSelectionView {
  const factory CommandSelectionView({
    required int count,
    @Default(1) int minCount,
    @Default(false) bool canAccept,
  }) = _CommandSelectionView;
}

/// The observable state of one drawing tab's command session.
///
/// Idle and running are separate shapes so a UI cannot read a prompt from an
/// idle tab or forget to clear one when the command ends. The controller in
/// `command_controller.dart` owns the transitions; hosts only render this.
@freezed
sealed class CommandState with _$CommandState {
  const factory CommandState.idle({String? lastCommandId}) = CommandIdle;

  const factory CommandState.running({
    required String commandId,
    required String title,
    required ChangeSource source,
    CommandPromptView? prompt,
    CommandInputView? input,
    CommandSelectionView? selection,
    String? status,
  }) = CommandRunning;
}
