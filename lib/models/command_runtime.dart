import 'package:freezed_annotation/freezed_annotation.dart';

part 'command_runtime.freezed.dart';

/// Commands running on each open drawing tab.
///
/// One drawing may wait for a point while another draws, so the runtime keeps
/// this per [DocumentSession.id] instead of exposing one global "running
/// command". The workspace mirrors the active tab's entry for the UI.
@freezed
sealed class CommandRuntimeModel with _$CommandRuntimeModel {
  const factory CommandRuntimeModel({
    @Default(<String, String>{}) Map<String, String> runningCommands,
    @Default(<String, String>{}) Map<String, String> lastCommands,
  }) = _CommandRuntimeModel;
}
