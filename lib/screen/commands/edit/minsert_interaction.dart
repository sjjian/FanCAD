import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../../../commands/edit/helpers.dart';
import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// Block name and its attributes, the grid size, then the insertion point.
class MinsertInteraction extends CommandInteractionWidget {
  const MinsertInteraction(super.session, super.tools);

  @override
  CommandInteractionState<MinsertInteraction> createState() => _MinsertInteractionState();
}

class _MinsertInteractionState extends CommandInteractionState<MinsertInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'name':
        final name = await prompts.text(
          prompt: prompts.l10n.prompt_enter_block_name,
        );
        if (name == null) return const CommandStep.cancel();
        final attributes = <String, String>{};
        final block = insertableBlock(prompts.session.document, name);
        if (block != null) {
          for (final def in prompts.session.document.attdefsOf(block.name)) {
            if (!def.asksOnInsert) continue;
            attributes[def.tag] =
                await prompts.text(
                  prompt:
                      'INSERT  ${def.prompt.isEmpty ? def.tag : def.prompt}:',
                  defaultValue: def.defaultValue,
                ) ??
                def.defaultValue;
          }
        }
        return StepBuilder(widget.session.spec, decl).add(name).extra('attributes', attributes).build();
      case 'at':
        return stepOf(prompts.point(
          prompt: prompts.l10n.prompt_specify_insertion_point,
        ));
      case 'columns':
        return stepOf(prompts.integer(
          prompt: prompts.l10n.prompt_enter_columns,
          defaultValue: 1,
        ));
      case 'rows':
        return stepOf(prompts.integer(
          prompt: prompts.l10n.prompt_enter_rows,
          defaultValue: 1,
        ));
      case 'columnSpacing':
        if ((values.value<int>('columns') ?? 1) == 1) return const CommandStep.skip();
        return stepOf(prompts.number(
          prompt: prompts.l10n.prompt_specify_column_distance,
        ));
      case 'rowSpacing':
        if ((values.value<int>('rows') ?? 1) == 1) return const CommandStep.skip();
        return stepOf(prompts.number(prompt: prompts.l10n.prompt_specify_row_distance));
      default:
        return const CommandStep.skip();
    }
  }
}
