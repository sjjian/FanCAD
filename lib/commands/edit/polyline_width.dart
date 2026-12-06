import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.polylineWidth',
  title: 'Polyline Width',
  category: _category,
  description:
      'Sets the constant width of selected polylines. Zero is a hairline; '
      'a donut is the same field, so this is how a wide stroke is edited '
      'after it is drawn.',
  aliases: ['plwidth', 'peditw'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'width',
      required: false,
      description: 'Constant width of the stroke',
    ),
  ],
);

class EditPolylineWidthCommand extends Command {
  const EditPolylineWidthCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return const CommandResult.cancelled();

    final targets = <PolylineEntity>[
      for (final id in ids)
        if (context.document.entity(id) case final PolylineEntity polyline)
          polyline,
    ];
    if (targets.isEmpty) {
      return const CommandResult.failed(
        'Select at least one polyline to set width.',
      );
    }

    final width = run.value<double>('width') ?? targets.first.constantWidth;
    if (width < 0) {
      return const CommandResult.failed('The width cannot be negative.');
    }

    final committed = context.edit('Polyline Width', (transaction) {
      for (final polyline in targets) {
        if ((polyline.constantWidth - width).abs() < 1e-12) continue;
        transaction.modify(
          PolylineEntity(
            id: polyline.id,
            props: polyline.props,
            vertices: polyline.vertices,
            closed: polyline.closed,
            constantWidth: width,
          ),
        );
      }
    });
    if (committed == null) {
      return const CommandResult.failed(
        'Nothing changed; the width is already that value, or the '
        'polylines are on a locked layer.',
      );
    }
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Set width on ${targets.length} polyline(s).',
      transaction: committed,
    );
  }
}
