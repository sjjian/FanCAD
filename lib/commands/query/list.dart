import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'describe.dart';

const _category = 'Inquiry';

const _spec = CommandSpec(
  id: 'query.list',
  title: 'List',
  category: _category,
  description: 'Reports the full properties of the selected objects.',
  aliases: ['li', 'list'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
  ],
);

class QueryListCommand extends Command {
  const QueryListCommand(CommandHost host) : super(host: host);

  @override
  CommandSpec get spec => _spec;

  @override
  CommandRisk get risk => CommandRisk.readOnly;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return const CommandResult.cancelled();
    final records = <Map<String, Object?>>[];
    final notes = <String>[];
    var written = 0;
    for (final id in ids.take(500)) {
      final entity = session.document.entity(id);
      if (entity == null) continue;
      final record = describeEntity(session.document, entity);
      records.add(record);
      if (written < 20) {
        notes.add(_formatRecord(entity, record));
        written++;
      }
    }
    if (records.length > 20) {
      notes.add('... and ${records.length - 20} more.');
    }
    shell.revealPanel('properties');
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Listed ${records.length} object(s).',
      data: {'entities': records},
      notes: notes,
    );
  }
}

String _formatRecord(CadEntity entity, Map<String, Object?> record) {
  final parts = <String>[];
  for (final entry in record.entries) {
    if (entry.key == 'id' || entry.key == 'kind') continue;
    final value = entry.value;
    if (value is List && value.length == 2 && value.first is num) {
      parts.add(
        '${entry.key}=(${(value[0] as num).toStringAsFixed(3)}, '
        '${(value[1] as num).toStringAsFixed(3)})',
      );
    } else if (value is num) {
      parts.add('${entry.key}=${value.toStringAsFixed(3)}');
    } else if (value is! List && value != null) {
      parts.add('${entry.key}=$value');
    }
  }
  return '${entity.displayId}  ${parts.join('  ')}';
}
