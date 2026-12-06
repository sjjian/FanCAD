import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';
import 'preview.dart';

class RotateInteraction extends CommandInteractionWidget {
  const RotateInteraction(super.session, super.tools);

  @override
  CommandInteractionState<RotateInteraction> createState() => _RotateInteractionState();
}

class _RotateInteractionState extends CommandInteractionState<RotateInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'ids':
        return stepOf(prompts.selection(
          prompt: prompts.l10n.prompt_select_objects_to_rotate,
        ));
      case 'base':
        return stepOf(prompts.point(prompt: prompts.l10n.prompt_specify_base_point));
      case 'angle':
        final ids = values.value<List<int>>('ids') ?? const <int>[];
        final base = values.value<Vec2>('base');
        if (base == null) return const CommandStep.cancel();
        return stepOf(prompts.angle(
          prompt: prompts.l10n.prompt_specify_rotation_angle,
          anchor: base,
          preview: (cursor) => [
            OverlayArc(center: base, radius: base.distanceTo(cursor)),
            ...ghostOf(
              prompts.session.document,
              ids,
              Mat3.rotationAbout((cursor - base).angle, base),
            ),
          ],
        ));
      default:
        return const CommandStep.cancel();
    }
  }
}
