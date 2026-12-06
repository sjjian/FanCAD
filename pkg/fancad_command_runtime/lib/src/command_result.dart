// ignore_for_file: invalid_annotation_target

import 'package:fancad_core/fancad_core.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'command_result.g.dart';

/// The outcome of running an operation.
@immutable
@JsonSerializable(
  createFactory: false,
  includeIfNull: false,
  ignoreUnannotated: true,
)
class CommandResult {
  const CommandResult({
    required this.status,
    this.message = '',
    this.data,
    this.transaction,
  });

  const CommandResult.ok({this.message = '', this.data})
    : status = CommandStatus.ok,
      transaction = null;

  const CommandResult.cancelled([this.message = 'Cancelled'])
    : status = CommandStatus.cancelled,
      data = null,
      transaction = null;

  const CommandResult.failed(this.message)
    : status = CommandStatus.failed,
      data = null,
      transaction = null;

  @JsonKey(toJson: _statusName)
  final CommandStatus status;
  @JsonKey(toJson: _omitEmptyString)
  final String message;

  /// Structured payload. Returned verbatim to plugins and, for AI tool calls,
  /// serialized as the tool result.
  ///
  /// A map rather than a free-form object, because this value has to survive
  /// JSON serialisation on its way to a plugin or a model, and a named field is
  /// the difference between a result the caller can read and one it has to
  /// guess at.
  @JsonKey()
  final Map<String, Object?>? data;

  /// The transaction this operation produced, when it changed the drawing.
  @JsonKey(name: 'change', includeIfNull: false, toJson: _transactionChange)
  final CommittedTransaction? transaction;

  bool get isOk => status == CommandStatus.ok;
  bool get isCancelled => status == CommandStatus.cancelled;
  bool get isFailed => status == CommandStatus.failed;

  Map<String, Object?> toJson() => _$CommandResultToJson(this);

  @override
  String toString() => 'CommandResult(${status.name}: $message)';
}

enum CommandStatus { ok, cancelled, failed }

String _statusName(CommandStatus status) => status.name;

String? _omitEmptyString(String value) => value.isEmpty ? null : value;

Map<String, Object?>? _transactionChange(CommittedTransaction? transaction) {
  if (transaction == null) return null;
  return {
    'label': transaction.label,
    'summary': transaction.summarize(),
    'added': transaction.change.added,
    'removed': transaction.change.removed,
    'modified': transaction.change.modified,
  };
}
