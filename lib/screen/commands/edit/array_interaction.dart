import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

class ArrayInteraction extends CommandInteractionWidget {
  const ArrayInteraction(super.session, super.tools);

  @override
  CommandInteractionState<ArrayInteraction> createState() => _ArrayInteractionState();
}

class _ArrayInteractionState extends CommandInteractionState<ArrayInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'ids':
        return stepOf(prompts.selection(
          prompt: prompts.l10n.prompt_select_objects_to_array,
        ));
      case 'columns':
        return stepOf(prompts.integer(
          prompt: prompts.l10n.prompt_enter_columns,
          defaultValue: 3,
        ));
      case 'rows':
        return stepOf(prompts.integer(
          prompt: prompts.l10n.prompt_enter_rows,
          defaultValue: 3,
        ));
      case 'columnSpacing':
        return stepOf(prompts.number(prompt: prompts.l10n.prompt_enter_column_spacing));
      case 'rowSpacing':
        return stepOf(prompts.number(prompt: prompts.l10n.prompt_enter_row_spacing));
      default:
        return const CommandStep.cancel();
    }
  }
}
