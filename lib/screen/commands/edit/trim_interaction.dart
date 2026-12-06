import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// Pick the edges once, then keep picking objects until Enter or Escape.
class TrimInteraction extends CommandInteractionWidget {
  const TrimInteraction(super.session, super.tools, {this.extend = false});

  final bool extend;

  @override
  CommandInteractionState<TrimInteraction> createState() =>
      _TrimInteractionState();
}

/// The same edge-picking flow for EXTEND.
class ExtendInteraction extends TrimInteraction {
  const ExtendInteraction(super.session, super.tools) : super(extend: true);
}

class _TrimInteractionState extends CommandInteractionState<TrimInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
  switch (decl.name) {
    case 'edges':
      return stepOf(prompts.selection(
        prompt: widget.extend
            ? prompts.l10n.prompt_select_boundary_edges
            : prompts.l10n.prompt_select_cutting_edges,
      ));
    case 'target':
      final targets = <int>[];
      while (true) {
        final ids = await prompts.selection(
          prompt: widget.extend
              ? prompts.l10n.prompt_select_object_to_extend
              : prompts.l10n.prompt_select_object_to_trim,
          single: true,
          clearFirst: true,
        );
        if (ids == null || ids.isEmpty) break;
        targets.add(ids.first);
      }
      if (targets.isEmpty) return const CommandStep.cancel();
      return StepBuilder(widget.session.spec, decl).add(null).extra('targets', targets).build();
    case 'pick':
      return const CommandStep.skip();
    default:
      return const CommandStep.skip();
  }
}
}
