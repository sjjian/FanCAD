import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';
import 'preview.dart';

class ScaleInteraction extends CommandInteractionWidget {
  const ScaleInteraction(super.session, super.tools);

  @override
  CommandInteractionState<ScaleInteraction> createState() => _ScaleInteractionState();
}

class _ScaleInteractionState extends CommandInteractionState<ScaleInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'ids':
        return stepOf(prompts.selection(
          prompt: prompts.l10n.prompt_select_objects_to_scale,
        ));
      case 'base':
        return stepOf(prompts.point(prompt: prompts.l10n.prompt_specify_base_point));
      case 'factor':
        final ids = values.value<List<int>>('ids') ?? const <int>[];
        final base = values.value<Vec2>('base');
        if (base == null) return const CommandStep.cancel();
        return stepOf(prompts.distance(
          prompt: prompts.l10n.prompt_specify_scale_factor,
          anchor: base,
          defaultValue: 1,
          preview: (cursor) {
            final scale = base.distanceTo(cursor);
            if (scale <= 0) return const <OverlayShape>[];
            return [
              OverlayLine(base, cursor),
              ...ghostOf(
                prompts.session.document,
                ids,
                Mat3.scalingAbout(scale, scale, base),
              ),
            ];
          },
        ));
      default:
        return const CommandStep.cancel();
    }
  }
}
