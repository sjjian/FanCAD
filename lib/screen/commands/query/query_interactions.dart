import '../../widgets/interaction/command_interaction_widget.dart';
import 'dart:math' as math;

import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

class AngleInteraction extends CommandInteractionWidget {
  const AngleInteraction(super.session, super.tools);

  @override
  CommandInteractionState<AngleInteraction> createState() => _AngleInteractionState();
}

class _AngleInteractionState extends CommandInteractionState<AngleInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'vertex':
        return stepOf(prompts.point(prompt: prompts.l10n.prompt_specify_vertex));
      case 'first':
        final vertex = values.value<Vec2>('vertex');
        if (vertex == null) return const CommandStep.cancel();
        return stepOf(prompts.point(
          prompt: prompts.l10n.prompt_specify_first_ray_point,
          anchor: vertex,
          markers: [vertex],
          preview: (cursor) => [OverlayLine(vertex, cursor)],
        ));
      case 'second':
        final vertex = values.value<Vec2>('vertex');
        final first = values.value<Vec2>('first');
        if (vertex == null || first == null) return const CommandStep.cancel();
        return stepOf(prompts.point(
          prompt: prompts.l10n.prompt_specify_second_ray_point,
          anchor: vertex,
          markers: [vertex, first],
          preview: (cursor) {
            final radius = vertex.distanceTo(first);
            if (radius <= 0) return [OverlayLine(vertex, cursor)];
            final start = (first - vertex).angle;
            var sweep = (cursor - vertex).angle - start;
            while (sweep <= -math.pi) {
              sweep += math.pi * 2;
            }
            while (sweep > math.pi) {
              sweep -= math.pi * 2;
            }
            return [
              OverlayLine(vertex, first),
              OverlayLine(vertex, cursor),
              OverlayArc(
                center: vertex,
                radius: radius * 0.35,
                startAngle: sweep >= 0 ? start : start + sweep,
                sweep: sweep.abs(),
              ),
            ];
          },
        ));
      default:
        return const CommandStep.skip();
    }
  }
}

class DistanceInteraction extends CommandInteractionWidget {
  const DistanceInteraction(super.session, super.tools);

  @override
  CommandInteractionState<DistanceInteraction> createState() => _DistanceInteractionState();
}

class _DistanceInteractionState extends CommandInteractionState<DistanceInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'from':
        return stepOf(prompts.point(prompt: prompts.l10n.prompt_specify_first_point));
      case 'to':
        final from = values.value<Vec2>('from');
        if (from == null) return const CommandStep.cancel();
        return stepOf(prompts.point(
          prompt: prompts.l10n.prompt_specify_second_point,
          anchor: from,
          markers: [from],
          preview: (cursor) => [OverlayLine(from, cursor)],
        ));
      default:
        return const CommandStep.skip();
    }
  }
}

class IdPointInteraction extends CommandInteractionWidget {
  const IdPointInteraction(super.session, super.tools);

  @override
  CommandInteractionState<IdPointInteraction> createState() => _IdPointInteractionState();
}

class _IdPointInteractionState extends CommandInteractionState<IdPointInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    if (decl.name != 'at') return const CommandStep.skip();
    return stepOf(prompts.point(prompt: prompts.l10n.prompt_specify_point));
  }
}
