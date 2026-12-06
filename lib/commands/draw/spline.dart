import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'helpers.dart';

const _category = 'Draw';

const _spec = CommandSpec(
  id: 'draw.spline',
  title: 'Spline',
  category: _category,
  description:
      'Draws a clamped B-spline. Control-point mode pulls the curve toward '
      'the clicks and only guarantees the ends. Fit mode interpolates every '
      'point. Pass a points array to create it non-interactively.',
  aliases: ['spl', 'spline'],
  inputs: [
    InputDecl(
      kind: InputKind.keyword,
      name: 'method',
      required: false,
      description: 'Control or Fit',
    ),
    InputDecl(
      kind: InputKind.points,
      name: 'points',
      required: false,
      handOff: true,
      description: 'Array of [x, y] points',
    ),
  ],
);

class DrawSplineCommand extends Command {
  const DrawSplineCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final points = run.value<List<Vec2>>('points') ?? const <Vec2>[];
    if (points.length < 2) {
      return const CommandResult.failed(
        'Spline needs points as [[x, y], [x, y], ...] with at least two '
        'vertices.',
      );
    }
    final fit = _usesFit(run.value<String>('method'));
    final spline = fit
        ? EditOperations.splineFromFit(
            points,
            props: EntityProps(layer: context.document.currentLayer),
          )
        : EditOperations.splineFromControls(
            points,
            props: EntityProps(layer: context.document.currentLayer),
          );
    if (spline == null) {
      return CommandResult.failed(
        fit
            ? 'Need at least two fit points that can be interpolated.'
            : 'Need at least two control points.',
      );
    }
    return commitDraw(context, 'Spline', [spline]);
  }
}

bool _usesFit(String? method) => (method ?? '').trim().toLowerCase() == 'fit';
