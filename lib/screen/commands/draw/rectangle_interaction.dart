import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// Two opposite corners, with the rectangle following the cursor after the
/// first one.
class RectangleInteraction extends CommandInteractionWidget {
  const RectangleInteraction(super.session, super.tools);

  @override
  CommandInteractionState<RectangleInteraction> createState() => _RectangleInteractionState();
}

class _RectangleInteractionState extends CommandInteractionState<RectangleInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'corner1':
        return stepOf(prompts.point(prompt: prompts.l10n.prompt_specify_first_corner));
      case 'corner2':
        final first = values.value<Vec2>('corner1')!;
        return stepOf(prompts.point(
          prompt: prompts.l10n.prompt_specify_opposite_corner,
          anchor: first,
          preview: (cursor) => [OverlayRect(first, cursor)],
        ));
      default:
        return const CommandStep.cancel();
    }
  }
}
