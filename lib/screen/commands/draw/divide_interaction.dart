import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// Pick the object, choose the segments, then confirm where the markers land.
class DivideInteraction extends CommandInteractionWidget {
  const DivideInteraction(super.session, super.tools);

  @override
  CommandInteractionState<DivideInteraction> createState() => _DivideInteractionState();
}

class _DivideInteractionState extends CommandInteractionState<DivideInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'target':
        final ids = await prompts.selection(
          prompt: prompts.l10n.prompt_select_object_to_divide,
          single: true,
          clearFirst: true,
        );
        return ids == null ? const CommandStep.cancel() : StepBuilder(widget.session.spec, decl).add(ids.first).build();
      case 'segments':
        return _askSegments(
          widget.session.spec,
          decl,
          values,
          prompts,
        );
      default:
        return const CommandStep.cancel();
    }
  }

  Future<CommandStep> _askSegments(
    CommandSpec spec,
    InputDecl decl,
    CommandRun values,
    InteractionTools prompts,
  ) async {
    final segments = await prompts.integer(
      prompt: prompts.l10n.prompt_enter_segments,
      defaultValue: 2,
    );
    if (segments == null) return const CommandStep.cancel();
    final builder = StepBuilder(spec, decl).add(segments);
    final targetId = values.value<int>('target');
    final target = targetId == null
        ? null
        : prompts.session.document.entity(targetId);
    if (target is! Curve) return builder.build();
    final points = EditOperations.divide(target, segments);
    if (points.isEmpty) return builder.build();
    final accepted = await prompts.confirm(
      prompt: prompts.l10n.prompt_place_n_points(points.length),
      defaultValue: true,
    );
    if (accepted != true) return const CommandStep.cancel();
    return builder.extra('points', points).build();
  }
}
