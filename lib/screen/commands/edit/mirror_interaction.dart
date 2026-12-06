import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';
import 'preview.dart';

class MirrorInteraction extends CommandInteractionWidget {
  const MirrorInteraction(super.session, super.tools);

  @override
  CommandInteractionState<MirrorInteraction> createState() => _MirrorInteractionState();
}

class _MirrorInteractionState extends CommandInteractionState<MirrorInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'ids':
        return stepOf(prompts.selection(
          prompt: prompts.l10n.prompt_select_objects_to_mirror,
        ));
      case 'first':
        return stepOf(prompts.point(prompt: prompts.l10n.prompt_specify_mirror_first));
      case 'second':
        final ids = values.value<List<int>>('ids') ?? const <int>[];
        final first = values.value<Vec2>('first');
        if (first == null) return const CommandStep.cancel();
        return stepOf(prompts.point(
          prompt: prompts.l10n.prompt_specify_mirror_second,
          anchor: first,
          preview: (cursor) => [
            OverlayLine(first, cursor),
            ...ghostOf(
              prompts.session.document,
              ids,
              Mat3.mirror(first, cursor - first),
            ),
          ],
        ));
      case 'keepOriginal':
        return StepBuilder(widget.session.spec, decl).add(true).build();
      default:
        return const CommandStep.cancel();
    }
  }
}
