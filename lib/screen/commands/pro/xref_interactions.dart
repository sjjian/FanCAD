import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';
import '../../../models/command_interaction.dart';

import '../../../commands/command_base.dart';
import '../../../commands/pro/xref_helpers.dart';
import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// Picks an xref by name when the argument and the selection both leave the
/// choice open.
class XrefNameInteraction extends CommandInteractionWidget {
  const XrefNameInteraction(super.session, super.tools);

  @override
  CommandInteractionState<XrefNameInteraction> createState() => _XrefNameInteractionState();
}

class _XrefNameInteractionState extends CommandInteractionState<XrefNameInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    if (decl.name != 'name') return const CommandStep.skip();
    final document = prompts.session.document;
    if (values.has('name')) return const CommandStep.skip();
    final selected = prompts.session.selection.ids;
    for (final id in selected) {
      final entity = document.entity(id);
      if (entity is! InsertEntity) continue;
      if (xrefNamed(document, entity.blockName) != null) {
        return const CommandStep.skip();
      }
    }
    final xrefs = [
      for (final block in document.blocks.values)
        if (block.isXref) block,
    ];
    if (xrefs.length == 1) return const CommandStep.skip();
    if (xrefs.isEmpty) return const CommandStep.cancel();
    final l10n = prompts.l10n;
    return stepOf(prompts.text(
      prompt: l10n.prompt_select_xref,
      candidates: xrefCandidatesFor(document, selected, l10n),
      validator: (raw) => xrefNamed(document, raw) == null
          ? InputValidation.reject(l10n.xref_missing(raw))
          : InputValidation.accept(raw),
    ));
  }
}
