import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'helpers.dart';

const _category = 'Draw';

const _spec = CommandSpec(
  id: 'draw.measure',
  title: 'Measure',
  category: _category,
  description:
      'Places point markers at a fixed spacing along a line, polyline, '
      'arc or circle. Open objects start from the nearer end; a circle '
      'starts at the pick. Endpoints are not marked. A bulge is followed '
      'as its arc, not the chord.',
  aliases: ['me', 'measure'],
  inputs: [
    InputDecl(
      kind: InputKind.entity,
      name: 'target',
      interactive: true,
      required: false,
      description: 'The object to measure',
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'spacing',
      description: 'Distance between markers',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'pick',
      interactive: true,
      required: false,
      description: 'A point nearer the end to start from',
    ),
  ],
);

class DrawMeasureCommand extends Command {
  const DrawMeasureCommand();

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
    if (target == null) return const CommandResult.cancelled();
    if (target is! LineEntity &&
        target is! PolylineEntity &&
        target is! ArcEntity &&
        target is! CircleEntity) {
      return const CommandResult.failed(
        'Measure supports lines, polylines, arcs and circles.',
      );
    }
    final pick =
        run.value<Vec2>('pick') ??
        run.value<Vec2>('pick') ??
        _defaultPick(target);
    final spacing = run.value<double>('spacing')!;
    if (spacing <= 0) {
      return const CommandResult.failed('The spacing must be positive.');
    }
    final points = _measured(target, spacing, pick);
    if (points.isEmpty) {
      return const CommandResult.failed(
        'The object is shorter than the spacing, so nothing was placed.',
      );
    }
    final props = EntityProps(layer: session.document.currentLayer);
    return commitDraw(session, run, 'Measure', [
      for (final at in points) PointEntity(id: 0, props: props, position: at),
    ]);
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
    final CadEntity measured;
    if (target is LineEntity) {
      measured = target;
    } else if (target is PolylineEntity) {
      measured = target;
    } else if (target is ArcEntity) {
      measured = target;
    } else if (target is CircleEntity) {
      measured = target;
    } else {
      return null;
    }
    final spacing = partial.value<double>('spacing');
    if (spacing == null || spacing <= 0) return null;
    return (cursor) => [
      for (final at in _measured(measured, spacing, cursor)) OverlayPoint(at),
    ];
  }
}

Vec2 _defaultPick(CadEntity target) => switch (target) {
  LineEntity(:final start) => start,
  PolylineEntity() => target.vertexAt(0),
  ArcEntity(:final startPoint) => startPoint,
  CircleEntity(:final center) => center,
  _ => const Vec2(0, 0),
};

List<Vec2> _measured(CadEntity target, double spacing, Vec2 pick) =>
    switch (target) {
      LineEntity() => EditOperations.measureLine(target, spacing, pick),
      PolylineEntity() => EditOperations.measurePolyline(target, spacing, pick),
      ArcEntity() => EditOperations.measureArc(target, spacing, pick),
      CircleEntity() => EditOperations.measureCircle(target, spacing, pick),
      _ => const <Vec2>[],
    };
