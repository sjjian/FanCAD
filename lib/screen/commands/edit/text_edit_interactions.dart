import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../../commands/edit/helpers.dart';
import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

class DimensionTextInteraction extends CommandInteractionWidget {
  const DimensionTextInteraction(super.session, super.tools);

  @override
  CommandInteractionState<DimensionTextInteraction> createState() => _DimensionTextInteractionState();
}

class _DimensionTextInteractionState extends CommandInteractionState<DimensionTextInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'ids':
        return stepOf(prompts.selection(prompt: prompts.l10n.prompt_select_dimensions));
      case 'text':
        final targets = _targets(values, prompts);
        return stepOf(prompts.text(
          prompt: prompts.l10n.prompt_enter_dimension_text,
          defaultValue: targets.isEmpty ? '' : targets.first.overrideText,
        ));
      default:
        return const CommandStep.skip();
    }
  }

  List<DimensionEntity> _targets(CommandRun values, InteractionTools prompts) {
    final ids = values.value<List<int>>('ids') ?? const <int>[];
    return [
      for (final id in ids)
        if (prompts.session.document.entity(id) case final DimensionEntity dim)
          dim,
    ];
  }
}

class JustifyTextInteraction extends CommandInteractionWidget {
  const JustifyTextInteraction(super.session, super.tools);

  @override
  CommandInteractionState<JustifyTextInteraction> createState() => _JustifyTextInteractionState();
}

class _JustifyTextInteractionState extends CommandInteractionState<JustifyTextInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'ids':
        return stepOf(prompts.selection(
          prompt: prompts.l10n.prompt_select_text_objects,
        ));
      case 'justify':
        return stepOf(prompts.text(prompt: prompts.l10n.prompt_enter_justification));
      default:
        return const CommandStep.skip();
    }
  }
}

class TextContentInteraction extends CommandInteractionWidget {
  const TextContentInteraction(super.session, super.tools);

  @override
  CommandInteractionState<TextContentInteraction> createState() => _TextContentInteractionState();
}

class _TextContentInteractionState extends CommandInteractionState<TextContentInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'ids':
        return stepOf(prompts.selection(
          prompt: prompts.l10n.prompt_select_text_mtext_dim,
        ));
      case 'text':
        final ids = values.value<List<int>>('ids') ?? const <int>[];
        final first = ids.isEmpty
            ? null
            : prompts.session.document.entity(ids.first);
        return stepOf(prompts.text(
          prompt: prompts.l10n.prompt_enter_new_text,
          defaultValue: first == null
              ? ''
              : textEditFieldValue(first, document: prompts.session.document),
        ));
      default:
        return const CommandStep.skip();
    }
  }
}
