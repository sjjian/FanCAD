import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';
import 'preview.dart';

class MoveInteraction extends CommandInteractionWidget {
  const MoveInteraction(super.session, super.tools);

  @override
  CommandInteractionState<MoveInteraction> createState() => _MoveInteractionState();
}

class _MoveInteractionState extends CommandInteractionState<MoveInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'ids':
        return stepOf(prompts.selection(prompt: prompts.l10n.prompt_select_objects));
      case 'from':
        return stepOf(prompts.point(prompt: prompts.l10n.prompt_specify_base_point));
      case 'to':
        final ids = values.value<List<int>>('ids') ?? const <int>[];
        final from = values.value<Vec2>('from');
        if (from == null) return const CommandStep.cancel();
        return stepOf(prompts.point(
          prompt: prompts.l10n.prompt_specify_second_point,
          anchor: from,
          preview: (cursor) => [
            OverlayLine(from, cursor),
            ...ghostOf(
              prompts.session.document,
              ids,
              Mat3.translation(cursor.x - from.x, cursor.y - from.y),
            ),
          ],
        ));
      default:
        return const CommandStep.cancel();
    }
  }
}
