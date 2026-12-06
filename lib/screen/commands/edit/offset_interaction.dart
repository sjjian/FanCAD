import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../../commands/edit/helpers.dart';
import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

class OffsetInteraction extends CommandInteractionWidget {
  const OffsetInteraction(super.session, super.tools);

  @override
  CommandInteractionState<OffsetInteraction> createState() => _OffsetInteractionState();
}

class _OffsetInteractionState extends CommandInteractionState<OffsetInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'distance':
        return stepOf(prompts.number(
          prompt: prompts.l10n.prompt_specify_offset_distance,
        ));
      case 'ids':
        return stepOf(prompts.selection(
          prompt: prompts.l10n.prompt_select_objects_to_offset,
        ));
      case 'side':
        final distance = values.value<double>('distance') ?? 0;
        final ids = values.value<List<int>>('ids') ?? const <int>[];
        if (distance <= 0 || ids.isEmpty) return const CommandStep.cancel();
        final document = prompts.session.document;
        return stepOf(prompts.point(
          prompt: prompts.l10n.prompt_specify_offset_side,
          preview: (cursor) => [
            for (final id in ids)
              if (document.entity(id) case final CadEntity entity)
                if (EditOperations.offset(entity, distance, cursor)
                    case final CadEntity offset)
                  ...editOutline(document, offset),
          ],
        ));
      default:
        return const CommandStep.cancel();
    }
  }
}
