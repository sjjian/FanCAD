import 'package:fancad_core/fancad_core.dart';
import 'package:meta/meta.dart';

/// The outcome of running an operation.
@immutable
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

  final CommandStatus status;
  final String message;

  /// Structured payload returned to plugins and serialized for tool calls.
  final Map<String, Object?>? data;

  /// The transaction this operation produced, when it changed the drawing.
  final CommittedTransaction? transaction;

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
