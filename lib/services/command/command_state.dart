import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'command_state.freezed.dart';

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
/// idle tab or forget to clear one when the command ends. The run in
/// `command_run.dart` owns the transitions; hosts only render this.
///
/// The prompt message lives on the command line, and the field's text lives in
/// [CommandInputView]; this state only carries what belongs to the run itself.
@freezed
sealed class CommandState with _$CommandState {
  const factory CommandState.idle({String? lastCommandId}) = CommandIdle;

  const factory CommandState.running({
    required String commandId,
    required String title,
    required ChangeSource source,
    CommandSelectionView? selection,
    String? status,
  }) = CommandRunning;
}
