import 'dart:math' as math;

import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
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
      required: false,
      description: 'A point inside the area to fill',
    ),
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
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
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final pattern = run.value<String>('pattern') ?? 'SOLID';
    final scale = run.value<double>('scale') ?? 1;
    if (scale <= 0) {
      return const CommandResult.failed('Hatch scale must be positive.');
    }
    final angle = (run.value<double>('angle') ?? 0) * math.pi / 180;
    final inside = run.value<Vec2>('inside');
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    final loops = _hatchLoops(context, inside: inside, ids: ids);
    if (loops.isEmpty) {
      return CommandResult.failed(
        inside == null && ids.isNotEmpty
            ? 'None of the selected objects form a closed boundary.'
            : 'No closed boundary encloses that point.',
      );
    }
    return commitDraw(context, 'Hatch', [
      HatchEntity(
        id: 0,
        props: EntityProps(layer: context.document.currentLayer),
        loops: loops,
        patternName: pattern.toUpperCase(),
        solid: pattern.toUpperCase() == 'SOLID',
        patternScale: scale,
        patternAngle: angle,
      ),
    ]);
  }
}

List<HatchLoop> _hatchLoops(
  CommandContext context, {
  required Vec2? inside,
  required List<int> ids,
}) {
  if (inside != null) {
    return EditOperations.boundaryFromPick(
      _hatchCandidates(context, ids),
      inside,
    );
  }
  if (ids.isNotEmpty) return hatchLoopsFromClosed(context, ids);
  return const [];
}

Iterable<CadEntity> _hatchCandidates(CommandContext context, List<int> ids) {
  if (ids.isNotEmpty) {
    return [
      for (final id in ids)
        if (context.document.entity(id) != null) context.document.entity(id)!,
    ];
  }
  return context.document.activeEntities;
}

/// Closed rings from explicit ids; shared with REGION.
List<HatchLoop> hatchLoopsFromClosed(CommandContext context, List<int> ids) {
  final loops = <HatchLoop>[];
  for (final id in ids) {
    final entity = context.document.entity(id);
    if (entity == null) continue;
    final sink = PolylineSink();
    entity.emit(context.document.emitContext(tolerance: 0.05), sink);
    for (var i = 0; i < sink.polylines.length; i++) {
      if (!sink.closedFlags[i]) continue;
      if (sink.polylines[i].length < 6) continue;
      loops.add(HatchLoop(vertices: sink.polylines[i]));
    }
  }
  return loops;
}
