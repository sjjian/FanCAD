import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// Method, then control/fit points with a live curve preview.
class SplineInteraction extends CommandInteractionWidget {
  const SplineInteraction(super.session, super.tools);

  @override
  CommandInteractionState<SplineInteraction> createState() => _SplineInteractionState();
}

class _SplineInteractionState extends CommandInteractionState<SplineInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'method':
        // A caller that already supplied the points never chooses a method.
        if (values.has('points')) return StepBuilder(widget.session.spec, decl).add('Control').build();
        return stepOf(prompts.keyword(
          prompt: prompts.l10n.prompt_enter_spline_method,
          options: const ['Control', 'Fit'],
          defaultValue: 'Control',
        ));
      case 'points':
        final fit = _usesFit(values.value<String>('method'));
        final kind = fit ? 'fit' : 'control';
        final points = <Vec2>[];
        while (true) {
          final keywords = [if (points.isNotEmpty) 'Undo'];
          final pick = await prompts.pointOrKeyword(
            prompt: points.isEmpty
                ? prompts.l10n.prompt_specify_first_kind_point(kind)
                : prompts.l10n.prompt_specify_next_kind_point_esc(kind),
            anchor: points.isEmpty ? null : points.last,
            keywords: keywords,
            markers: List.of(points),
            preview: points.isEmpty
                ? null
                : (cursor) => _overlay([...points, cursor], fit: fit),
          );
          if (pick == null) break;
          if (pick.keyword == 'Undo') {
            if (points.isNotEmpty) points.removeLast();
            continue;
          }
          final next = pick.point;
          if (next == null) break;
          points.add(next);
        }
        if (points.length < 2) return const CommandStep.cancel();
        return StepBuilder(widget.session.spec, decl).add(List<Vec2>.unmodifiable(points)).build();
      default:
        return const CommandStep.cancel();
    }
  }
}

bool _usesFit(String? method) => (method ?? '').trim().toLowerCase() == 'fit';

List<OverlayShape> _overlay(List<Vec2> points, {bool fit = false}) {
  final spline = fit
      ? EditOperations.splineFromFit(points)
      : EditOperations.splineFromControls(points);
  if (spline == null) return [OverlayPolyline(List.of(points))];
  final sampled = Flatten.bspline(
    controlPoints: spline.controlPoints,
    knots: spline.knots,
    degree: spline.degree,
    tolerance: 0.2,
  );
  return [
    OverlayPolyline(List.of(points), dashed: true),
    OverlayPolyline([
      for (var i = 0; i + 1 < sampled.length; i += 2)
        Vec2(sampled[i], sampled[i + 1]),
    ]),
  ];
}
