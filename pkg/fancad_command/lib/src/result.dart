import 'package:fancad_core/fancad_core.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'result.freezed.dart';

/// The outcome of running a command.
@freezed
sealed class CommandResult with _$CommandResult {
  const CommandResult._();

  const factory CommandResult({
    required CommandStatus status,
    @Default('') String message,
    Map<String, Object?>? data,
    @Default(<String>[]) List<String> notes,
    CommittedTransaction? transaction,
  }) = CommandResultGeneric;

  const factory CommandResult.ok({
    @Default('') String message,
    Map<String, Object?>? data,
    @Default(<String>[]) List<String> notes,
    CommittedTransaction? transaction,
  }) = CommandResultOk;

  const factory CommandResult.cancelled([
    @Default('Cancelled') String message,
  ]) = CommandResultCancelled;

  const factory CommandResult.failed(String message) = CommandResultFailed;

  CommandStatus get status => switch (this) {
    CommandResultGeneric(:final status) => status,
    CommandResultOk() => CommandStatus.ok,
    CommandResultCancelled() => CommandStatus.cancelled,
    CommandResultFailed() => CommandStatus.failed,
  };

  Map<String, Object?>? get data => switch (this) {
    CommandResultGeneric(:final data) => data,
    CommandResultOk(:final data) => data,
    _ => null,
  };

  List<String> get notes => switch (this) {
    CommandResultGeneric(:final notes) => notes,
    CommandResultOk(:final notes) => notes,
    _ => const [],
  };

  CommittedTransaction? get transaction => switch (this) {
    CommandResultGeneric(:final transaction) => transaction,
    CommandResultOk(:final transaction) => transaction,
    _ => null,
  };

  bool get isOk => status == CommandStatus.ok;
  bool get isCancelled => status == CommandStatus.cancelled;
  bool get isFailed => status == CommandStatus.failed;

  Map<String, Object?> toJson() => {
    'status': status.name,
    if (message.isNotEmpty) 'message': message,
    if (data != null) 'data': data,
    if (transaction != null) 'change': _transactionChange(transaction!),
  };

  @override
  String toString() => 'CommandResult(${status.name}: $message)';
}

enum CommandStatus { ok, cancelled, failed }

Map<String, Object?> _transactionChange(CommittedTransaction transaction) => {
  'label': transaction.label,
  'summary': transaction.summarize(),
  'added': transaction.change.added,
  'removed': transaction.change.removed,
  'modified': transaction.change.modified,
};
