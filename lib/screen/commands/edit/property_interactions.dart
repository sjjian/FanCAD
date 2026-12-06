import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import '../../../models/command_interaction.dart';

import '../../../commands/command_base.dart';
import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

class ChangeColorInteraction extends CommandInteractionWidget {
  const ChangeColorInteraction(super.session, super.tools);

  @override
  CommandInteractionState<ChangeColorInteraction> createState() => _ChangeColorInteractionState();
}

class _ChangeColorInteractionState extends CommandInteractionState<ChangeColorInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'ids':
        return stepOf(prompts.selection(
          prompt: prompts.l10n.prompt_select_objects_recolour,
        ));
      case 'color':
        return stepOf(prompts.text(prompt: prompts.l10n.prompt_enter_colour));
      default:
        return const CommandStep.skip();
    }
  }
}

class ChangeLayerInteraction extends CommandInteractionWidget {
  const ChangeLayerInteraction(super.session, super.tools);

  @override
  CommandInteractionState<ChangeLayerInteraction> createState() => _ChangeLayerInteractionState();
}

class _ChangeLayerInteractionState extends CommandInteractionState<ChangeLayerInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'ids':
        return stepOf(prompts.selection(
          prompt: prompts.l10n.prompt_select_objects_change_layer,
        ));
      case 'layer':
        final l10n = prompts.l10n;
        return stepOf(prompts.text(
          prompt: l10n.prompt_enter_layer_name,
          candidates: layerCandidatesFor(
            prompts.session.document,
            prompts.session.selection.ids,
            l10n,
          ),
          validator: (raw) => prompts.session.document.layer(raw) == null
              ? InputValidation.reject(l10n.layer_missing(raw))
              : InputValidation.accept(
                  prompts.session.document.layer(raw)!.name,
                ),
        ));
      default:
        return const CommandStep.skip();
    }
  }
}

class ChangeLinetypeInteraction extends CommandInteractionWidget {
  const ChangeLinetypeInteraction(super.session, super.tools);

  @override
  CommandInteractionState<ChangeLinetypeInteraction> createState() => _ChangeLinetypeInteractionState();
}

class _ChangeLinetypeInteractionState extends CommandInteractionState<ChangeLinetypeInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'ids':
        return stepOf(prompts.selection(prompt: prompts.l10n.prompt_select_objects));
      case 'linetype':
        return stepOf(prompts.text(prompt: prompts.l10n.prompt_enter_linetype_name));
      default:
        return const CommandStep.skip();
    }
  }
}

class ChangeLineweightInteraction extends CommandInteractionWidget {
  const ChangeLineweightInteraction(super.session, super.tools);

  @override
  CommandInteractionState<ChangeLineweightInteraction> createState() => _ChangeLineweightInteractionState();
}

class _ChangeLineweightInteractionState extends CommandInteractionState<ChangeLineweightInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'ids':
        return stepOf(prompts.selection(prompt: prompts.l10n.prompt_select_objects));
      case 'weight':
        return stepOf(prompts.text(prompt: prompts.l10n.prompt_enter_lineweight));
      default:
        return const CommandStep.skip();
    }
  }
}
