import '../../widgets/interaction/command_interaction_widget.dart';
import 'dart:math' as math;

import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// Centre, first axis, then the other radius, each step previewing the shape.
class EllipseInteraction extends CommandInteractionWidget {
  const EllipseInteraction(super.session, super.tools);

  @override
  CommandInteractionState<EllipseInteraction> createState() => _EllipseInteractionState();
}

class _EllipseInteractionState extends CommandInteractionState<EllipseInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'center':
        return stepOf(prompts.point(prompt: prompts.l10n.prompt_specify_center));
      case 'axisEnd':
        final center = values.value<Vec2>('center')!;
        return stepOf(prompts.point(
          prompt: prompts.l10n.prompt_specify_axis_endpoint,
          anchor: center,
          markers: [center],
          preview: (cursor) => [OverlayLine(center, cursor)],
        ));
      case 'otherRadius':
        final center = values.value<Vec2>('center')!;
        final axisEnd = values.value<Vec2>('axisEnd')!;
        return stepOf(prompts.distance(
          prompt: prompts.l10n.prompt_specify_other_axis_distance,
          anchor: center,
          markers: [center, axisEnd],
          preview: (cursor) {
            final ellipse = EditOperations.ellipse(
              center: center,
              axisEnd: axisEnd,
              otherRadius: center.distanceTo(cursor),
            );
            if (ellipse == null) return [OverlayLine(center, axisEnd)];
            return _overlay(ellipse);
          },
        ));
      default:
        return const CommandStep.cancel();
    }
  }
}

List<OverlayShape> _overlay(EllipseEntity ellipse) {
  final majorLength = ellipse.majorAxis.length;
  final points = Flatten.ellipse(
    center: ellipse.center,
    major: ellipse.majorAxis,
    ratio: ellipse.ratio,
    startParam: 0,
    endParam: math.pi * 2,
    tolerance: math.max(majorLength * 0.02, 0.05),
  );
  return [
    OverlayPolyline([
      for (var i = 0; i + 1 < points.length; i += 2)
        Vec2(points[i], points[i + 1]),
    ], closed: true),
    OverlayLine(
      ellipse.center,
      ellipse.center + ellipse.majorAxis,
      dashed: true,
    ),
  ];
}
