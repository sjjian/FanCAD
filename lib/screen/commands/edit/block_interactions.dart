import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import '../../../models/command_interaction.dart';

import '../../../commands/command_base.dart';
import '../../../commands/edit/helpers.dart';
import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// Selection, block name, base point; the description stays a default.
class BlockInteraction extends CommandInteractionWidget {
  const BlockInteraction(super.session, super.tools);

  @override
  CommandInteractionState<BlockInteraction> createState() => _BlockInteractionState();
}

class _BlockInteractionState extends CommandInteractionState<BlockInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'ids':
        return stepOf(prompts.selection(prompt: prompts.l10n.prompt_select_objects));
      case 'name':
        final l10n = prompts.l10n;
        return stepOf(prompts.text(
          prompt: l10n.prompt_enter_block_name,
          candidates: blockCandidatesFor(
            prompts.session.document,
            prompts.session.selection.ids,
            l10n,
          ),
          validator: (raw) {
            if (raw.isEmpty) {
              return InputValidation.reject(l10n.block_name_required);
            }
            if (raw.startsWith('*')) {
              return InputValidation.reject(l10n.block_name_reserved);
            }
            final taken = prompts.session.document.blocks.keys.any(
              (existing) => existing.toUpperCase() == raw.toUpperCase(),
            );
            return taken
                ? InputValidation.reject(l10n.block_already_exists(raw))
                : InputValidation.accept(raw);
          },
        ));
      case 'base':
        return stepOf(prompts.point(
          prompt: prompts.l10n.prompt_specify_insertion_base,
        ));
      default:
        return const CommandStep.skip();
    }
  }
}

/// Just the block name, for BEDIT, BINFO and BDELETE.
class BlockNameInteraction extends CommandInteractionWidget {
  const BlockNameInteraction(super.session, super.tools);

  @override
  CommandInteractionState<BlockNameInteraction> createState() => _BlockNameInteractionState();
}

class _BlockNameInteractionState extends CommandInteractionState<BlockNameInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    if (decl.name != 'name') return const CommandStep.skip();
    final l10n = prompts.l10n;
    return stepOf(prompts.text(
      prompt: l10n.prompt_enter_block_name,
      candidates: blockCandidatesFor(
        prompts.session.document,
        prompts.session.selection.ids,
        l10n,
        includeXref: false,
      ),
      validator: (raw) => insertableBlock(prompts.session.document, raw) == null
          ? InputValidation.reject(l10n.block_missing(raw))
          : InputValidation.accept(raw),
    ));
  }
}
