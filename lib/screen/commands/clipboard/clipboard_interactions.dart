import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../../../commands/clipboard/capture.dart';
import '../../../services/clipboard.dart';
import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

class CopyBaseInteraction extends CommandInteractionWidget {
  const CopyBaseInteraction(super.session, super.tools);

  @override
  CommandInteractionState<CopyBaseInteraction> createState() =>
      _CopyBaseInteractionState();
}

class _CopyBaseInteractionState
    extends CommandInteractionState<CopyBaseInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'from':
        return stepOf(
          prompts.point(prompt: prompts.l10n.prompt_specify_base_point),
        );
      case 'ids':
        return stepOf(
          prompts.selection(prompt: prompts.l10n.prompt_select_objects),
        );
      default:
        return const CommandStep.skip();
    }
  }
}

class PasteInteraction extends CommandInteractionWidget {
  const PasteInteraction(super.session, super.tools);

  @override
  CommandInteractionState<PasteInteraction> createState() =>
      _PasteInteractionState();
}

class _PasteInteractionState extends CommandInteractionState<PasteInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    if (decl.name != 'to') return const CommandStep.skip();
    final clip = ClipboardStore.latest?.clip;
    if (clip == null || clip.isEmpty) {
      return stepOf(
        prompts.point(prompt: prompts.l10n.prompt_specify_insertion_point),
      );
    }
    final base = clip.basePoint;
    final ghost = pastePreviewShapes(clip, styles: prompts.session.document);
    return stepOf(
      prompts.point(
        prompt: prompts.l10n.prompt_specify_insertion_point,
        preview: (cursor) {
          final delta = cursor - base;
          return [for (final shape in ghost) shape.translated(delta)];
        },
      ),
    );
  }
}
