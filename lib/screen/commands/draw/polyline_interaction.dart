import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../../commands/draw/helpers.dart';
import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// Vertices until Escape or Close, then the declared points and closed flag.
class PolylineInteraction extends CommandInteractionWidget {
  const PolylineInteraction(super.session, super.tools);

  @override
  CommandInteractionState<PolylineInteraction> createState() => _PolylineInteractionState();
}

class _PolylineInteractionState extends CommandInteractionState<PolylineInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    final points = <Vec2>[];
    var closed = values.value<bool>('closed') ?? false;
    while (true) {
      final keywords = vertexKeywords(points.length);
      final pick = await prompts.pointOrKeyword(
        prompt: points.isEmpty
            ? prompts.l10n.prompt_specify_start_point
            : prompts.l10n.prompt_specify_next_point_esc,
        anchor: points.isEmpty ? null : points.last,
        keywords: keywords,
        markers: List.of(points),
        preview: points.isEmpty
            ? null
            : (cursor) => [
                OverlayPolyline(List.of(points)),
                OverlayLine(points.last, cursor),
                if (points.length >= 2)
                  OverlayLine(points.first, cursor, dashed: true),
              ],
      );
      if (pick == null) break;
      if (pick.keyword == 'Undo') {
        if (points.isNotEmpty) points.removeLast();
        continue;
      }
      if (pick.keyword == 'Close') {
        if (points.length >= 3) closed = true;
        break;
      }
      final next = pick.point;
      if (next == null) break;
      points.add(next);
    }
    if (points.length < 2) return const CommandStep.cancel();

    final step = StepBuilder(
      widget.session.spec,
      decl,
    ).add(List<Vec2>.unmodifiable(points));
    if (!values.has('closed')) step.add(closed);
    return step.build();
  }
}
