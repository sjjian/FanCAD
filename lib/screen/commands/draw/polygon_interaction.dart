import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// Sides, centre, then a radius that previews the inscribed polygon.
class PolygonInteraction extends CommandInteractionWidget {
  const PolygonInteraction(super.session, super.tools);

  @override
  CommandInteractionState<PolygonInteraction> createState() => _PolygonInteractionState();
}

class _PolygonInteractionState extends CommandInteractionState<PolygonInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'sides':
        return stepOf(prompts.integer(
          prompt: prompts.l10n.prompt_enter_sides,
          defaultValue: 6,
        ));
      case 'center':
        return stepOf(prompts.point(prompt: prompts.l10n.prompt_specify_center));
      case 'radius':
        final sides = values.value<int>('sides')!;
        final center = values.value<Vec2>('center')!;
        return stepOf(prompts.distance(
          prompt: prompts.l10n.prompt_specify_radius,
          anchor: center,
          markers: [center],
          preview: (cursor) {
            final radius = center.distanceTo(cursor);
            final polygon = EditOperations.polygon(
              center: center,
              radius: radius,
              sides: sides,
              startAngle: (cursor - center).angle,
            );
            return [
              OverlayPolyline([
                for (var i = 0; i < polygon.vertexCount; i++)
                  polygon.vertexAt(i),
              ], closed: true),
              OverlayArc(center: center, radius: radius),
            ];
          },
        ));
      default:
        return const CommandStep.cancel();
    }
  }
}
