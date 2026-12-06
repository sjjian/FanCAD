import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// An internal point or selected closed boundaries.
class RegionInteraction extends CommandInteractionWidget {
  const RegionInteraction(super.session, super.tools);

  @override
  CommandInteractionState<RegionInteraction> createState() => _RegionInteractionState();
}

class _RegionInteractionState extends CommandInteractionState<RegionInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'inside':
        if (values.has('ids')) return StepBuilder(widget.session.spec, decl).add(null).build();
        final answer = await prompts.pointOrKeyword(
          prompt: prompts.l10n.prompt_hatch_internal_or_select,
          keywords: const ['Select'],
        );
        if (answer == null) return const CommandStep.cancel();
        if (answer.isPoint) return StepBuilder(widget.session.spec, decl).add(answer.point).build();
        final ids = await prompts.selection(
          prompt: prompts.l10n.prompt_select_closed_boundaries,
        );
        if (ids == null || ids.isEmpty) return const CommandStep.cancel();
        return StepBuilder(widget.session.spec, decl).add(null).add(ids).build();
      case 'ids':
        return StepBuilder(widget.session.spec, decl).add(const <int>[]).build();
      default:
        return const CommandStep.cancel();
    }
  }
}
