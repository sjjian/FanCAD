import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// A selection of circles or arcs; size and extensions stay defaults.
class CenterMarkInteraction extends CommandInteractionWidget {
  const CenterMarkInteraction(super.session, super.tools);

  @override
  CommandInteractionState<CenterMarkInteraction> createState() => _CenterMarkInteractionState();
}

class _CenterMarkInteractionState extends CommandInteractionState<CenterMarkInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'ids':
        return stepOf(prompts.selection(
          prompt: prompts.l10n.prompt_select_circles_or_arcs,
        ));
      case 'size':
        return StepBuilder(widget.session.spec, decl).add(2.5).build();
      case 'extend':
        return StepBuilder(widget.session.spec, decl).add(true).build();
      default:
        return const CommandStep.cancel();
    }
  }
}
