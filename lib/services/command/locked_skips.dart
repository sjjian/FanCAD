import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

/// Adds the locked-layer note a person needs after a partial edit.
CommandResult noteLockedSkips(
  CommandResult result,
  DocumentSession session,
  Iterable<int> skipped,
) {
  final ids = skipped.toSet();
  if (ids.isEmpty) return result;
  final layers = <String>{};
  for (final id in ids) {
    final entity = session.document.entity(id);
    if (entity != null) layers.add(entity.props.layer);
  }
  final sortedLayers = layers.toList()..sort();
  final sortedIds = ids.toList()..sort();
  final where = sortedLayers.isEmpty
      ? ''
      : ' on locked ${sortedLayers.length == 1 ? 'layer' : 'layers'} '
            '${sortedLayers.map((layer) => '"$layer"').join(', ')}';
  final note =
      'Skipped ${sortedIds.length} '
      'object${sortedIds.length == 1 ? '' : 's'}$where.';
  final mentionsLocks = result.message.toLowerCase().contains('locked');
  final message = result.message.isEmpty
      ? note
      : mentionsLocks
      ? result.message
      : '${result.message} $note';
  final data = <String, Object?>{
    ...?result.data,
    'skipped': sortedIds,
    'blockedByLockedLayer': sortedIds,
    'lockedLayers': sortedLayers,
  };
  final status = result.isOk && result.transaction == null
      ? CommandStatus.failed
      : result.status;
  return CommandResult(
    status: status,
    message: message,
    data: data,
    notes: result.notes,
    transaction: result.transaction,
  );
}
