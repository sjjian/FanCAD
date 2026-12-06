import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import '../preview.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.lengthen',
  title: 'Lengthen',
  category: _category,
  description:
      'Changes the length of a line, open polyline or arc by moving the '
      'end you pick. A bulge grows or shrinks along its arc. Supply a '
      'total length, or a signed delta to add to the current length. An '
      'arc cannot be closed into a full circle.',
  aliases: ['len', 'lengthen'],
  inputs: [
    InputDecl(
      kind: InputKind.entity,
      name: 'target',
      interactive: true,
      required: false,
      description: 'The line, polyline or arc to lengthen',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'pick',
      interactive: true,
      required: false,
      description: 'A point nearer the end that should move',
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'total',
      interactive: true,
      required: false,
      description: 'Finished length',
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'delta',
      required: false,
      description: 'Length to add; negative shortens',
    ),
  ],
);

class EditLengthenCommand extends Command {
  const EditLengthenCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final targetId = run.value<int>('target');
    if (targetId == null) return const CommandResult.cancelled();
    final target = session.document.entity(targetId);
    if (target is! LineEntity &&
        target is! PolylineEntity &&
        target is! ArcEntity) {
      return const CommandResult.failed(
        'Lengthen supports lines, open polylines and arcs.',
      );
    }
    final entity = target as Curve;
    if (entity.isLoop) {
      return const CommandResult.failed(
        'Lengthen cannot change a closed polyline.',
      );
    }

    final pick = run.value<Vec2>('pick') ?? entity.along(1);
    final currentLength = EditOperations.lengthOf(entity);
    final total = run.value<double>('total');
    final delta = run.value<double>('delta');
    final result = EditOperations.lengthen(
      entity,
      pick,
      total: total,
      delta: delta,
    );
    if (result == null) {
      return const CommandResult.failed(
        'The resulting length must be positive.',
      );
    }
    if ((EditOperations.lengthOf(result) - currentLength).abs() < 1e-12) {
      return const CommandResult.cancelled('The length is unchanged.');
    }

    final committed = editCommand(session, run, 'Lengthen', (transaction) {
      transaction.modify(result);
    });
    if (committed == null) {
      return const CommandResult.failed(
        'Nothing was lengthened; the object may be on a locked layer.',
      );
    }
    session.selection.replace([targetId]);
    return CommandResult(
      status: CommandStatus.ok,
      message:
          'Lengthen: ${EditOperations.lengthOf(result).toStringAsFixed(4)}.',
      transaction: committed,
    );
  }

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) {
    if (current.name != 'pick') return null;
    final targetId = partial.value<int>('target');
    final target = targetId == null ? null : document.entity(targetId);
    if (target is! LineEntity &&
        target is! PolylineEntity &&
        target is! ArcEntity) {
      return null;
    }
    final curve = target as Curve;
    return (cursor) => [
      ...previewOutline(document, target),
      OverlayPoint(lengthenAnchor(curve, cursor)),
    ];
  }
}

/// The end LENGTHEN leaves in place.
Vec2 lengthenAnchor(Curve target, Vec2 pick) =>
    target.along(EditOperations.nearerStart(target, pick) ? 1 : 0);

/// Total length implied by dragging the moving end toward [cursor].
double lengthenPreviewTotal(CadEntity target, Vec2 pick, Vec2 cursor) {
  if (target is LineEntity) {
    return lengthenAnchor(target, pick).distanceTo(cursor);
  }
  if (target is ArcEntity) {
    final fromStart =
        pick.distanceSquaredTo(target.startPoint) <=
        pick.distanceSquaredTo(target.endPoint);
    final cursorAngle = (cursor - target.center).angle;
    final sweep = fromStart
        ? angularSweep(cursorAngle, target.endAngle)
        : angularSweep(target.startAngle, cursorAngle);
    return target.radius * sweep;
  }
  if (target is! PolylineEntity || target.vertexCount < 2) {
    return 0;
  }
  final start = target.vertexAt(0);
  final end = target.vertexAt(target.vertexCount - 1);
  final fromStart =
      pick.distanceSquaredTo(start) <= pick.distanceSquaredTo(end);
  final moving = fromStart ? start : end;
  final inward = fromStart
      ? target.vertexAt(1)
      : target.vertexAt(target.vertexCount - 2);
  return EditOperations.lengthOf(target) -
      moving.distanceTo(inward) +
      inward.distanceTo(cursor);
}

List<OverlayShape> lengthenOverlay(CadEntity? preview) {
  return switch (preview) {
    LineEntity(:final start, :final end) => [
      OverlayLine(start, end, dashed: false),
    ],
    PolylineEntity() => [
      OverlayPolyline([
        for (var i = 0; i < preview.vertexCount; i++) preview.vertexAt(i),
      ]),
    ],
    ArcEntity() => [
      OverlayArc(
        center: preview.center,
        radius: preview.radius,
        startAngle: preview.startAngle,
        sweep: preview.sweep,
      ),
    ],
    _ => const [],
  };
}
