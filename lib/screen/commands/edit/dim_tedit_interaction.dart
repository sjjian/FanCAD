import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

class DimTeditInteraction extends CommandInteractionWidget {
  const DimTeditInteraction(super.session, super.tools);

  @override
  CommandInteractionState<DimTeditInteraction> createState() => _DimTeditInteractionState();
}

class _DimTeditInteractionState extends CommandInteractionState<DimTeditInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'ids':
        return stepOf(prompts.selection(prompt: prompts.l10n.prompt_select_dimensions));
      case 'at':
        final ids = values.value<List<int>>('ids') ?? const <int>[];
        final first = ids.isEmpty
            ? null
            : prompts.session.document.entity(ids.first);
        if (first is! DimensionEntity) return const CommandStep.cancel();
        return stepOf(prompts.point(
          prompt: prompts.l10n.prompt_specify_dim_text_location,
          anchor: first.textPosition,
          preview: (cursor) => [OverlayLine(first.textPosition, cursor)],
        ));
      default:
        return const CommandStep.skip();
    }
  }
}
