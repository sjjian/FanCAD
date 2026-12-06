import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// Tag, prompt (defaults to the tag), default value, height, then placement.
class AttdefInteraction extends CommandInteractionWidget {
  const AttdefInteraction(super.session, super.tools);

  @override
  CommandInteractionState<AttdefInteraction> createState() => _AttdefInteractionState();
}

class _AttdefInteractionState extends CommandInteractionState<AttdefInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'tag':
        return stepOf(prompts.text(prompt: prompts.l10n.prompt_enter_attribute_tag));
      case 'prompt':
        return stepOf(prompts.text(
          prompt: prompts.l10n.prompt_enter_attribute_prompt,
          defaultValue: values.value<String>('tag') ?? '',
        ));
      case 'value':
        return stepOf(prompts.text(
          prompt: prompts.l10n.prompt_enter_default_value,
          defaultValue: '',
        ));
      case 'height':
        return stepOf(prompts.number(
          prompt: prompts.l10n.prompt_specify_height,
          defaultValue: 2.5,
        ));
      case 'at':
        return stepOf(prompts.point(
          prompt: prompts.l10n.prompt_specify_insertion_point,
        ));
      default:
        return const CommandStep.cancel();
    }
  }
}
