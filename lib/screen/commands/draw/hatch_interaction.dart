import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// An internal point or a set of closed boundaries; pattern settings stay
/// defaults unless the caller supplied them.
class HatchInteraction extends CommandInteractionWidget {
  const HatchInteraction(super.session, super.tools);

  @override
  CommandInteractionState<HatchInteraction> createState() => _HatchInteractionState();
}

class _HatchInteractionState extends CommandInteractionState<HatchInteraction> {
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
      case 'pattern':
        return StepBuilder(widget.session.spec, decl).add('SOLID').build();
      case 'scale':
        return StepBuilder(widget.session.spec, decl).add(1.0).build();
      case 'angle':
        return StepBuilder(widget.session.spec, decl).add(0.0).build();
      default:
        return const CommandStep.cancel();
    }
  }
}
