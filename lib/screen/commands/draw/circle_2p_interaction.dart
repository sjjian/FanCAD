import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// Two diameter ends, with the circle already following the second point.
class Circle2pInteraction extends CommandInteractionWidget {
  const Circle2pInteraction(super.session, super.tools);

  @override
  CommandInteractionState<Circle2pInteraction> createState() => _Circle2pInteractionState();
}

class _Circle2pInteractionState extends CommandInteractionState<Circle2pInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'first':
        return stepOf(prompts.point(
          prompt: prompts.l10n.prompt_specify_first_diameter_end,
        ));
      case 'second':
        final first = values.value<Vec2>('first')!;
        return stepOf(prompts.point(
          prompt: prompts.l10n.prompt_specify_second_diameter_end,
          anchor: first,
          markers: [first],
          preview: (cursor) => [
            OverlayArc(
              center: first.lerp(cursor, 0.5),
              radius: first.distanceTo(cursor) / 2,
            ),
            OverlayLine(first, cursor),
          ],
        ));
      default:
        return const CommandStep.cancel();
    }
  }
}
