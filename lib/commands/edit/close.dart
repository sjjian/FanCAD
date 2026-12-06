import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.close',
  title: 'Close Polyline',
  category: _category,
  description:
      'Closes the selected open polylines by connecting the last vertex '
      'back to the first. Already-closed polylines are left alone.',
  aliases: ['pedit', 'plclose'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
  ],
);

class EditCloseCommand extends Command {
  const EditCloseCommand();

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
          !entity.closed &&
          entity.vertexCount >= 2) {
        targets.add(entity);
      }
    }
    if (targets.isEmpty) {
      return const CommandResult.failed(
        'Select at least one open polyline with two or more vertices.',
      );
    }

    final committed = context.edit('Close Polyline', (transaction) {
      for (final polyline in targets) {
        transaction.modify(
          PolylineEntity(
            id: polyline.id,
            props: polyline.props,
            vertices: polyline.vertices,
            closed: true,
            constantWidth: polyline.constantWidth,
          ),
        );
      }
    });
    if (committed == null) {
      return const CommandResult.failed(
        'Nothing was closed; the polylines may be on a locked layer.',
      );
    }
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Closed ${targets.length} polyline(s).',
      transaction: committed,
    );
  }
}
