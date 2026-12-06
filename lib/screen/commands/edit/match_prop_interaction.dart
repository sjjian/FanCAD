import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

class MatchPropInteraction extends CommandInteractionWidget {
  const MatchPropInteraction(super.session, super.tools);

  @override
  CommandInteractionState<MatchPropInteraction> createState() => _MatchPropInteractionState();
}

class _MatchPropInteractionState extends CommandInteractionState<MatchPropInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'source':
        final ids = await prompts.selection(
          prompt: prompts.l10n.prompt_select_source_object,
          single: true,
          clearFirst: true,
        );
        return ids == null ? const CommandStep.cancel() : StepBuilder(widget.session.spec, decl).add(ids.first).build();
      case 'ids':
        return stepOf(prompts.selection(
          prompt: prompts.l10n.prompt_select_destination_objects,
          clearFirst: true,
        ));
      default:
        return const CommandStep.skip();
    }
  }
}
