import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// Ray: a start point, then a direction previewed as a solid line.
class RayInteraction extends CommandInteractionWidget {
  const RayInteraction(super.session, super.tools);

  @override
  CommandInteractionState<RayInteraction> createState() => _RayInteractionState();
}

class _RayInteractionState extends CommandInteractionState<RayInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'origin':
        return stepOf(prompts.point(prompt: prompts.l10n.prompt_specify_start_point));
      case 'through':
        final origin = values.value<Vec2>('origin')!;
        return stepOf(prompts.point(
          prompt: prompts.l10n.prompt_specify_through_point,
          anchor: origin,
          markers: [origin],
          preview: (cursor) => [OverlayLine(origin, cursor, dashed: false)],
        ));
      default:
        return const CommandStep.cancel();
    }
  }
}
