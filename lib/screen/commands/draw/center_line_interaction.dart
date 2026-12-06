import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// Two objects: a live pair already selected, or two single picks.
class CenterLineInteraction extends CommandInteractionWidget {
  const CenterLineInteraction(super.session, super.tools);

  @override
  CommandInteractionState<CenterLineInteraction> createState() => _CenterLineInteractionState();
}

class _CenterLineInteractionState extends CommandInteractionState<CenterLineInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'first':
        if (!values.has('second')) {
          final selected = prompts.session.selection.ids.toList();
          if (selected.length >= 2) {
            return StepBuilder(widget.session.spec, decl).add(selected[0]).add(selected[1]).build();
          }
        }
        final ids = await prompts.selection(
          prompt: prompts.l10n.prompt_select_first_line_circle_arc,
          single: true,
          clearFirst: true,
        );
        return ids == null ? const CommandStep.cancel() : StepBuilder(widget.session.spec, decl).add(ids.first).build();
      case 'second':
        final ids = await prompts.selection(
          prompt: prompts.l10n.prompt_select_second_line_circle_arc,
          single: true,
          clearFirst: true,
        );
        return ids == null ? const CommandStep.cancel() : StepBuilder(widget.session.spec, decl).add(ids.first).build();
      case 'extension':
        return StepBuilder(widget.session.spec, decl).add(2.5).build();
      default:
        return const CommandStep.cancel();
    }
  }
}
