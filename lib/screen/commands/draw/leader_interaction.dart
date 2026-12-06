import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// Vertices, then the annotation. Height and arrow are defaults, not questions.
class LeaderInteraction extends CommandInteractionWidget {
  const LeaderInteraction(super.session, super.tools);

  @override
  CommandInteractionState<LeaderInteraction> createState() => _LeaderInteractionState();
}

class _LeaderInteractionState extends CommandInteractionState<LeaderInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'points':
        final points = <Vec2>[];
        while (true) {
          final keywords = [if (points.isNotEmpty) 'Undo'];
          final pick = await prompts.pointOrKeyword(
            prompt: points.isEmpty
                ? prompts.l10n.prompt_specify_first_leader_point
                : prompts.l10n.prompt_specify_next_point_esc,
            anchor: points.isEmpty ? null : points.last,
            keywords: keywords,
            markers: List.of(points),
            preview: points.isEmpty
                ? null
                : (cursor) => [
                    OverlayPolyline(List.of(points)),
                    OverlayLine(points.last, cursor),
                  ],
          );
          if (pick == null) break;
          if (pick.keyword == 'Undo') {
            if (points.isNotEmpty) points.removeLast();
            continue;
          }
          final next = pick.point;
          if (next == null) break;
          if (points.isEmpty || next.distanceTo(points.last) > 1e-12) {
            points.add(next);
          }
        }
        if (points.length < 2) return const CommandStep.cancel();
        return StepBuilder(widget.session.spec, decl).add(List<Vec2>.unmodifiable(points)).build();
      case 'text':
        return stepOf(prompts.text(
          prompt: prompts.l10n.prompt_enter_annotation_none,
          defaultValue: '',
        ));
      case 'height':
        return StepBuilder(widget.session.spec, decl).add(2.5).build();
      case 'arrow':
        return StepBuilder(widget.session.spec, decl).add(true).build();
      default:
        return const CommandStep.cancel();
    }
  }
}
