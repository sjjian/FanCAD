import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.open',
  title: 'Open Polyline',
  category: _category,
  description:
      'Opens the selected closed polylines by dropping the closing segment. '
      'The vertices stay; only the loop is broken.',
  aliases: ['plopen'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
  ],
);

class EditOpenCommand extends Command {
  const EditOpenCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return const CommandResult.cancelled();

    final targets = <PolylineEntity>[];
    for (final id in ids) {
      final entity = context.document.entity(id);
      if (entity is PolylineEntity &&
          entity.closed &&
          entity.vertexCount >= 2) {
        targets.add(entity);
      }
    }
    if (targets.isEmpty) {
      return const CommandResult.failed('Select at least one closed polyline.');
    }

    final committed = context.edit('Open Polyline', (transaction) {
      for (final polyline in targets) {
        transaction.modify(
          PolylineEntity(
            id: polyline.id,
            props: polyline.props,
            vertices: polyline.vertices,
            closed: false,
            constantWidth: polyline.constantWidth,
          ),
        );
      }
    });
    if (committed == null) {
      return const CommandResult.failed(
        'Nothing was opened; the polylines may be on a locked layer.',
      );
    }
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Opened ${targets.length} polyline(s).',
      transaction: committed,
    );
  }
}
