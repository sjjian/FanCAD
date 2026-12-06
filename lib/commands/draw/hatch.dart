import 'dart:math' as math;

import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'helpers.dart';

const _category = 'Draw';

const _spec = CommandSpec(
  id: 'draw.hatch',
  title: 'Hatch',
  category: _category,
  description:
      'Fills the area around an internal point, or around selected '
      'closed boundaries. Four lines that meet still count as a boundary.',
  aliases: ['h', 'hatch'],
  inputs: [
    InputDecl(
      kind: InputKind.point,
      name: 'inside',
      interactive: true,
      required: false,
      description: 'A point inside the area to fill',
    ),
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      interactive: true,
      required: false,
      description: 'Closed boundaries to fill, or the curves to search',
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'pattern',
      required: false,
      defaultValue: 'SOLID',
      description: 'Pattern name, or SOLID for a solid fill',
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'scale',
      required: false,
      defaultValue: 1.0,
      description: 'Pattern scale',
    ),
    InputDecl(
      kind: InputKind.angle,
      name: 'angle',
      required: false,
      defaultValue: 0.0,
      description: 'Pattern rotation in degrees',
    ),
  ],
);

class DrawHatchCommand extends Command {
  const DrawHatchCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final pattern = run.value<String>('pattern') ?? 'SOLID';
    final scale = run.value<double>('scale') ?? 1;
    if (scale <= 0) {
      return const CommandResult.failed('Hatch scale must be positive.');
    }
    final angle = (run.value<double>('angle') ?? 0) * math.pi / 180;
    final inside = run.value<Vec2>('inside');
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    final loops = _hatchLoops(session, inside: inside, ids: ids);
    if (loops.isEmpty) {
      return CommandResult.failed(
        inside == null && ids.isNotEmpty
            ? 'None of the selected objects form a closed boundary.'
            : 'No closed boundary encloses that point.',
      );
    }
    return commitDraw(session, run, 'Hatch', [
      HatchEntity(
        id: 0,
        props: EntityProps(layer: session.document.currentLayer),
        loops: loops,
        patternName: pattern.toUpperCase(),
        solid: pattern.toUpperCase() == 'SOLID',
        patternScale: scale,
        patternAngle: angle,
      ),
    ]);
  }

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) {
    if (current.name != 'inside') return null;
    final ids = partial.value<List<int>>('ids') ?? const <int>[];
    return (cursor) {
      final candidates = ids.isEmpty
          ? document.activeEntities
          : [for (final id in ids) ?document.entity(id)];
      return hatchLoopOutlines(
        EditOperations.boundaryFromPick(candidates, cursor),
      );
    };
  }
}

/// Closed outlines for the boundary loops a hatch pick would fill.
List<OverlayPolyline> hatchLoopOutlines(Iterable<HatchLoop> loops) => [
  for (final loop in loops)
    OverlayPolyline([
      for (var i = 0; i + 1 < loop.vertices.length; i += 2)
        Vec2(loop.vertices[i], loop.vertices[i + 1]),
    ], closed: true),
];

List<HatchLoop> _hatchLoops(
  DocumentSession session, {
  required Vec2? inside,
  required List<int> ids,
}) {
  if (inside != null) {
    return EditOperations.boundaryFromPick(
      _hatchCandidates(session, ids),
      inside,
    );
  }
  if (ids.isNotEmpty) return hatchLoopsFromClosed(session, ids);
  return const [];
}

Iterable<CadEntity> _hatchCandidates(DocumentSession session, List<int> ids) {
  if (ids.isNotEmpty) {
    return [
      for (final id in ids)
        if (session.document.entity(id) != null) session.document.entity(id)!,
    ];
  }
  return session.document.activeEntities;
}

/// Closed rings from explicit ids; shared with REGION.
List<HatchLoop> hatchLoopsFromClosed(DocumentSession session, List<int> ids) {
  final loops = <HatchLoop>[];
  for (final id in ids) {
    final entity = session.document.entity(id);
    if (entity == null) continue;
    final sink = PolylineSink();
    entity.emit(session.document.emitContext(tolerance: 0.05), sink);
    for (var i = 0; i < sink.polylines.length; i++) {
      if (!sink.closedFlags[i]) continue;
      if (sink.polylines[i].length < 6) continue;
      loops.add(HatchLoop(vertices: sink.polylines[i]));
    }
  }
  return loops;
}
