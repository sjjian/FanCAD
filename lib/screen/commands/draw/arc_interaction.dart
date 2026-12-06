import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// Three points, with the arc drawn through them as soon as it exists.
class ArcInteraction extends CommandInteractionWidget {
  const ArcInteraction(super.session, super.tools);

  @override
  CommandInteractionState<ArcInteraction> createState() => _ArcInteractionState();
}

class _ArcInteractionState extends CommandInteractionState<ArcInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'start':
        return stepOf(prompts.point(prompt: prompts.l10n.prompt_specify_start_point));
      case 'via':
        final start = values.value<Vec2>('start')!;
        return stepOf(prompts.point(
          prompt: prompts.l10n.prompt_specify_second_point_on_arc,
          anchor: start,
          markers: [start],
          preview: (cursor) => [OverlayLine(start, cursor)],
        ));
      case 'end':
        final start = values.value<Vec2>('start')!;
        final via = values.value<Vec2>('via')!;
        return stepOf(prompts.point(
          prompt: prompts.l10n.prompt_specify_end_point,
          anchor: via,
          markers: [start, via],
          preview: (cursor) {
            final arc = EditOperations.arcThrough(start, via, cursor);
            if (arc == null) return [OverlayLine(start, cursor)];
            return [
              OverlayArc(
                center: arc.center,
                radius: arc.radius,
                startAngle: arc.startAngle,
                sweep: arc.sweep,
              ),
            ];
          },
        ));
      default:
        return const CommandStep.cancel();
    }
  }
}
