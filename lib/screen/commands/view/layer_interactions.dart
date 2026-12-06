import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../../../commands/command_base.dart';
import '../../../l10n/l10n.dart';
import '../../../models/command_interaction.dart';
import '../../widgets/interaction/command_interaction_widget.dart';
import '../../widgets/interaction/interaction_tools.dart';

/// A layer name with the drawing's layers as candidates.
class LayerNameInteraction extends CommandInteractionWidget {
  const LayerNameInteraction(super.session, super.tools, this.promptOf);

  final String Function(AppLocalizations l10n) promptOf;

  @override
  CommandInteractionState<LayerNameInteraction> createState() =>
      _LayerNameInteractionState();
}

class _LayerNameInteractionState
    extends CommandInteractionState<LayerNameInteraction> {
  @override
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) {
    if (decl.name != 'name') return Future.value(const CommandStep.skip());
    final l10n = prompts.l10n;
    final document = prompts.session.document;
    return stepOf(
      prompts.text(
        prompt: widget.promptOf(l10n),
        candidates: layerCandidatesFor(
          document,
          prompts.session.selection.ids,
          l10n,
        ),
        validator: (raw) => document.layer(raw) == null
            ? InputValidation.reject(l10n.layer_missing(raw))
            : InputValidation.accept(document.layer(raw)!.name),
      ),
    );
  }
}
