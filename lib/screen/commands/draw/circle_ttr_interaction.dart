import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../../commands/draw/circle_ttr.dart';
import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// Two tangent objects, then a radius that previews the tangent circle.
class CircleTtrInteraction extends CommandInteractionWidget {
  const CircleTtrInteraction(super.session, super.tools);

  @override
  CommandInteractionState<CircleTtrInteraction> createState() => _CircleTtrInteractionState();
}

class _CircleTtrInteractionState extends CommandInteractionState<CircleTtrInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'first':
        final ids = await prompts.selection(
          prompt: prompts.l10n.prompt_select_first_tangent,
          single: true,
          clearFirst: true,
        );
        if (ids == null) return const CommandStep.cancel();
        return StepBuilder(widget.session.spec, decl)
            .add(ids.first)
            .extra('pick1', prompts.lastPick ?? const Vec2(0, 0))
            .build();
      case 'second':
        final ids = await prompts.selection(
          prompt: prompts.l10n.prompt_select_second_tangent,
          single: true,
          clearFirst: true,
        );
        if (ids == null) return const CommandStep.cancel();
        return StepBuilder(widget.session.spec, decl)
            .add(ids.first)
            .extra('pick2', prompts.lastPick ?? const Vec2(0, 0))
            .build();
      case 'radius':
        final first = prompts.session.document.entity(
          values.value<int>('first')!,
        );
        final second = prompts.session.document.entity(
          values.value<int>('second')!,
        );
        if (first == null || second == null) return const CommandStep.cancel();
        final pick1 = values.extra<Vec2>('pick1') ?? tangentPick(first);
        final pick2 = values.extra<Vec2>('pick2') ?? tangentPick(second);
        return stepOf(prompts.distance(
          prompt: prompts.l10n.prompt_specify_radius,
          anchor: pick1,
          markers: [pick1, pick2],
          preview: (cursor) {
            final radius = pick1.distanceTo(cursor);
            if (radius <= 0) return const <OverlayShape>[];
            final preview = EditOperations.circleTangentRadius(
              first,
              second,
              radius,
              pick1,
              pick2,
            );
            if (preview == null) return [OverlayLine(pick1, cursor)];
            return [
              OverlayArc(center: preview.center, radius: preview.radius),
              OverlayLine(pick1, cursor),
            ];
          },
        ));
      case 'pick1':
        final first = prompts.session.document.entity(
          values.value<int>('first')!,
        );
        return StepBuilder(widget.session.spec, decl).add(values.extra<Vec2>('pick1') ??
              (first == null ? const Vec2(0, 0) : tangentPick(first)),).build();
      case 'pick2':
        final second = prompts.session.document.entity(
          values.value<int>('second')!,
        );
        return StepBuilder(widget.session.spec, decl).add(values.extra<Vec2>('pick2') ??
              (second == null ? const Vec2(0, 0) : tangentPick(second)),).build();
      default:
        return const CommandStep.cancel();
    }
  }
}
