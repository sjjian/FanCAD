import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../../commands/edit/lengthen.dart';
import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

class LengthenInteraction extends CommandInteractionWidget {
  const LengthenInteraction(super.session, super.tools);

  @override
  CommandInteractionState<LengthenInteraction> createState() => _LengthenInteractionState();
}

class _LengthenInteractionState extends CommandInteractionState<LengthenInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'target':
        final ids = await prompts.selection(
          prompt: prompts.l10n.prompt_select_line_pline_arc,
          single: true,
          clearFirst: true,
        );
        return ids == null ? const CommandStep.cancel() : StepBuilder(widget.session.spec, decl).add(ids.first).build();
      case 'pick':
        return stepOf(prompts.point(prompt: prompts.l10n.prompt_specify_nearer_end));
      case 'total':
        if (values.has('delta')) return StepBuilder(widget.session.spec, decl).add(null).build();
        final targetId = values.value<int>('target');
        final pick = values.value<Vec2>('pick');
        final target = targetId == null
            ? null
            : prompts.session.document.entity(targetId);
        if (target is! Curve || pick == null) return StepBuilder(widget.session.spec, decl).add(null).build();
        final anchor = lengthenAnchor(target, pick);
        return stepOf(prompts.distance(
          prompt: prompts.l10n.prompt_specify_total_length,
          anchor: anchor,
          defaultValue: EditOperations.lengthOf(target),
          preview: (cursor) {
            final total = lengthenPreviewTotal(target, pick, cursor);
            return lengthenOverlay(
              EditOperations.lengthen(target, pick, total: total),
            );
          },
        ));
      case 'delta':
        return StepBuilder(widget.session.spec, decl).add(null).build();
      default:
        return const CommandStep.cancel();
    }
  }
}
