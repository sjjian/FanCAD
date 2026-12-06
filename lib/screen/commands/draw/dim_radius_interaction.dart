import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// Pick a circle or arc, then the arrow tip; the leader follows the cursor.
class DimRadiusInteraction extends CommandInteractionWidget {
  const DimRadiusInteraction(
    super.session,
    super.tools, {
    this.diameter = false,
  });

  final bool diameter;

  @override
  CommandInteractionState<DimRadiusInteraction> createState() =>
      _DimRadiusInteractionState();
}

/// The same flow with the diameter leader.
class DimDiameterInteraction extends DimRadiusInteraction {
  const DimDiameterInteraction(super.session, super.tools)
    : super(diameter: true);
}

class _DimRadiusInteractionState extends CommandInteractionState<DimRadiusInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
  switch (decl.name) {
    case 'target':
      final ids = await prompts.selection(
        prompt: prompts.l10n.prompt_select_arc_or_circle,
        single: true,
        clearFirst: true,
      );
      return ids == null ? const CommandStep.cancel() : StepBuilder(widget.session.spec, decl).add(ids.first).build();
    case 'dimLine':
      final targetId = values.value<int>('target');
      final target = targetId == null
          ? null
          : prompts.session.document.entity(targetId);
      if (target == null) return const CommandStep.cancel();
      final center = target is CircleEntity
          ? target.center
          : target is ArcEntity
          ? target.center
          : null;
      if (center == null) return const CommandStep.cancel();
      return stepOf(prompts.point(
        prompt: prompts.l10n.prompt_specify_dim_line,
        anchor: center,
        preview: (cursor) {
          if (!widget.diameter) return [OverlayLine(center, cursor)];
          final dir = cursor - center;
          if (dir.length < 1e-9) return const <OverlayShape>[];
          final far = center - dir.normalized() * dir.length;
          return [OverlayLine(far, cursor)];
        },
      ));
    case 'style':
      return StepBuilder(widget.session.spec, decl).add('').build();
    default:
      return const CommandStep.cancel();
  }
}
}
