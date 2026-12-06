import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// Construction line: a point, then a direction that follows the cursor
/// forever.
class XlineInteraction extends CommandInteractionWidget {
  const XlineInteraction(super.session, super.tools);

  @override
  CommandInteractionState<XlineInteraction> createState() => _XlineInteractionState();
}

class _XlineInteractionState extends CommandInteractionState<XlineInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'origin':
        return stepOf(prompts.point(prompt: prompts.l10n.prompt_specify_a_point));
      case 'through':
        final origin = values.value<Vec2>('origin')!;
        return stepOf(prompts.point(
          prompt: prompts.l10n.prompt_specify_through_point,
          anchor: origin,
          markers: [origin],
          preview: (cursor) => [
            OverlayTrackingLine(origin, (cursor - origin).angle),
          ],
        ));
      default:
        return const CommandStep.cancel();
    }
  }
}
