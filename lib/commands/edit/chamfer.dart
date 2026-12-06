import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.chamfer',
  title: 'Chamfer',
  category: _category,
  description:
      'Cuts a straight bevel between two lines, or at vertices of a '
      'polyline. Pass all=true to chamfer every straight corner. The two '
      'distances are measured from the corner back along each segment; omit '
      'the second to use the same length on both.',
  aliases: ['cha', 'chamfer'],
  inputs: [
    InputDecl(
      kind: InputKind.distance,
      name: 'dist1',
      required: false,
      description: 'Distance along the first line',
    ),
    InputDecl(
      kind: InputKind.confirm,
      name: 'all',
      required: false,
      description: 'Bevel every straight vertex of a polyline',
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'dist2',
      required: false,
      description: 'Distance along the second line; defaults to dist1',
    ),
    InputDecl(
      kind: InputKind.entity,
      name: 'first',
      required: false,
      description: 'First line',
    ),
    InputDecl(
      kind: InputKind.entity,
      name: 'second',
      required: false,
      description: 'Second line',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'pick1',
      required: false,
      description: 'Point on the first line that marks the side to keep',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'pick2',
      required: false,
      description: 'Point on the second line that marks the side to keep',
    ),
  ],
);

class EditChamferCommand extends Command {
  const EditChamferCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  String? get icon => 'chamfer';

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final dist1 = run.value<double>('dist1') ?? 0;
    if (dist1 < 0) {
      return const CommandResult.failed('Distances cannot be negative.');
    }
    final dist2 = run.value<double>('dist2') ?? dist1;
    if (dist2 < 0) {
      return const CommandResult.failed('Distances cannot be negative.');
    }
    final all = run.value<bool>('all') ?? run.extra<bool>('autoAll') ?? false;
    final firstId = run.value<int>('first');
    final secondId = run.value<int>('second');
    if (firstId == null) return const CommandResult.cancelled();
    final first = context.document.entity(firstId);
    if (first == null) return const CommandResult.cancelled();

    if (first is PolylineEntity && (secondId == null || secondId == firstId)) {
      return _chamferPolyline(run, context, first, dist1, dist2, all);
    }

    final second = secondId == null ? null : context.document.entity(secondId);
    if (first is! LineEntity || second is! LineEntity) {
      return const CommandResult.failed(
        'Chamfer a polyline vertex, or two lines.',
      );
    }
    if (firstId == secondId) {
      return const CommandResult.failed('Select two different lines.');
    }

    final pick1 =
        run.value<Vec2>('pick1') ??
        run.extra<Vec2>('pickChoice') ??
        first.midpoint;
    final pick2 = run.value<Vec2>('pick2') ?? second.midpoint;
    final result = EditOperations.chamferLines(
      first,
      second,
      dist1,
      dist2,
      pick1,
      pick2,
      cutProps: EntityProps(layer: context.document.currentLayer),
    );
    if (result == null) {
      return const CommandResult.failed(
        'The two lines are parallel or do not form a chamferable corner.',
      );
    }

    final committed = context.edit('Chamfer', (transaction) {
      transaction
        ..modify(result.first)
        ..modify(result.second);
      if (result.cut != null) transaction.add(result.cut!);
    });
    if (committed == null) {
      return const CommandResult.failed(
        'Nothing was chamfered; the lines may be on a locked layer.',
      );
    }
    context.selection.replace([
      result.first.id,
      result.second.id,
      ...committed.change.added,
    ]);
    return CommandResult(
      status: CommandStatus.ok,
      message: result.cut == null
          ? 'Chamfer: lines meet at a sharp corner.'
          : 'Chamfer: ${dist1.toStringAsFixed(4)} x '
                '${dist2.toStringAsFixed(4)}.',
      data: {
        'ids': [result.first.id, result.second.id, ...committed.change.added],
      },
      transaction: committed,
    );
  }
}

Future<CommandResult> _chamferPolyline(
  CommandRun run,
  CommandContext context,
  PolylineEntity polyline,
  double dist1,
  double dist2,
  bool all,
) async {
  if (dist1 <= 0 || dist2 <= 0) {
    return const CommandResult.failed(
      'A polyline chamfer needs positive distances.',
    );
  }
  final pick = run.value<Vec2>('pick1') ?? run.extra<Vec2>('pickChoice');
  if (!all && pick == null) {
    return const CommandResult.failed('Pick the polyline vertex to bevel.');
  }
  final result = all
      ? EditOperations.chamferPolyline(polyline, dist1: dist1, dist2: dist2)
      : EditOperations.chamferPolylineVertex(
          polyline,
          pick!,
          dist1: dist1,
          dist2: dist2,
        );
  if (result == null) {
    return CommandResult.failed(
      all
          ? 'No polyline vertex could be chamfered; the distances may be '
                'longer than the adjoining segments.'
          : 'That vertex cannot be chamfered; the distances may be longer '
                'than the adjoining segments, or the corner may already be '
                'an arc.',
    );
  }
  final committed = context.edit('Chamfer', (transaction) {
    transaction.modify(result);
  });
  if (committed == null) {
    return const CommandResult.failed(
      'Nothing was chamfered; the polyline may be on a locked layer.',
    );
  }
  context.selection.replace([polyline.id]);
  return CommandResult(
    status: CommandStatus.ok,
    message: all
        ? 'Chamfer: polyline, ${dist1.toStringAsFixed(4)} x '
              '${dist2.toStringAsFixed(4)}.'
        : 'Chamfer: polyline vertex, ${dist1.toStringAsFixed(4)} x '
              '${dist2.toStringAsFixed(4)}.',
    data: {
      'ids': [polyline.id],
    },
    transaction: committed,
  );
}
