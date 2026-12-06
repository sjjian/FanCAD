import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';
import 'preview.dart';

class CopyInteraction extends CommandInteractionWidget {
  const CopyInteraction(super.session, super.tools);

  @override
  CommandInteractionState<CopyInteraction> createState() => _CopyInteractionState();
}

class _CopyInteractionState extends CommandInteractionState<CopyInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'ids':
        return stepOf(prompts.selection(prompt: prompts.l10n.prompt_select_objects));
      case 'from':
        return stepOf(prompts.point(prompt: prompts.l10n.prompt_specify_base_point));
      case 'to':
        final ids = values.value<List<int>>('ids') ?? const <int>[];
        final from = values.value<Vec2>('from');
        if (from == null) return const CommandStep.cancel();
        return stepOf(
          prompts.point(
            prompt: prompts.l10n.prompt_specify_second_point,
            anchor: from,
            preview: (cursor) => [
              OverlayLine(from, cursor),
              ...ghostOf(
                prompts.session.document,
                ids,
                Mat3.translation(cursor.x - from.x, cursor.y - from.y),
              ),
            ],
          ),
        );
      case 'destinations':
        if (values.has('destinations')) return StepBuilder(widget.session.spec, decl).add(null).build();
        final more = await _moreDestinations(values, prompts);
        return StepBuilder(widget.session.spec, decl).add(null).extra('moreDestinations', more).build();
      default:
        return const CommandStep.cancel();
    }
  }

  Future<List<Vec2>> _moreDestinations(
    CommandRun values,
    InteractionTools prompts,
  ) async {
    final ids = values.value<List<int>>('ids') ?? const <int>[];
    final from = values.value<Vec2>('from')!;
    final more = <Vec2>[];
    while (true) {
      final pick = await prompts.point(
        prompt: prompts.l10n.prompt_specify_second_point_esc,
        anchor: from,
        finishable: true,
        markers: [from],
        preview: (cursor) => [
          OverlayLine(from, cursor),
          ...ghostOf(
            prompts.session.document,
            ids,
            Mat3.translation(cursor.x - from.x, cursor.y - from.y),
          ),
        ],
      );
      if (pick == null) break;
      more.add(pick);
    }
    return more;
  }
}
