import 'dart:math' as math;

import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'helpers.dart';

const _category = 'Draw';

const _spec = CommandSpec(
  id: 'draw.donut',
  title: 'Donut',
  category: _category,
  description:
      'Draws a filled ring from an inside and outside diameter. A zero '
      'inside diameter is a filled disk. The result is a closed wide '
      'polyline, which is how DWG stores a donut.',
  aliases: ['do', 'donut'],
  inputs: [
    InputDecl(
      kind: InputKind.distance,
      name: 'inside',
      description: 'Inside diameter; 0 for a filled disk',
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'outside',
      description: 'Outside diameter',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'center',
      description: 'Centre of the donut',
    ),
  ],
);

class DrawDonutCommand extends Command {
  const DrawDonutCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final inside = run.value<double>('inside')!;
    final outside = run.value<double>('outside')!;
    if (inside < 0 || outside < 0) {
      return const CommandResult.failed('Diameters cannot be negative.');
    }
    final innerR = math.min(inside, outside) / 2;
    final outerR = math.max(inside, outside) / 2;
    if (outerR <= 0) {
      return const CommandResult.failed(
        'The outside diameter must be positive.',
      );
    }
    final centers =
        run.extra<List<Vec2>>('centers') ?? [run.value<Vec2>('center')!];
    final props = EntityProps(layer: context.document.currentLayer);
    final created = <CadEntity>[];
    for (final center in centers) {
      final donut = EditOperations.donut(
        center: center,
        innerRadius: innerR,
        outerRadius: outerR,
        props: props,
      );
      if (donut != null) created.add(donut);
    }
    if (created.isEmpty) return const CommandResult.cancelled();
    return commitDraw(context, 'Donut', created);
  }
}
