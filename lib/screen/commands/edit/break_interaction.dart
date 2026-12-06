import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

class BreakInteraction extends CommandInteractionWidget {
  const BreakInteraction(super.session, super.tools);

  @override
  CommandInteractionState<BreakInteraction> createState() => _BreakInteractionState();
}

class _BreakInteractionState extends CommandInteractionState<BreakInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'target':
        final ids = await prompts.selection(
          prompt: prompts.l10n.prompt_select_object_to_break,
          single: true,
          clearFirst: true,
        );
        return ids == null ? const CommandStep.cancel() : StepBuilder(widget.session.spec, decl).add(ids.first).build();
      case 'first':
        return stepOf(prompts.point(prompt: prompts.l10n.prompt_specify_first_break));
      case 'second':
        final first = values.value<Vec2>('first');
        return stepOf(prompts.pointOrKeyword(
          prompt: prompts.l10n.prompt_specify_second_break_esc,
          anchor: first,
          markers: [?first],
          preview: (cursor) => [if (first != null) OverlayLine(first, cursor)],
        ));
      default:
        return const CommandStep.cancel();
    }
  }
}
