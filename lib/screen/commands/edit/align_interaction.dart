import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';
import 'preview.dart';

class AlignInteraction extends CommandInteractionWidget {
  const AlignInteraction(super.session, super.tools);

  @override
  CommandInteractionState<AlignInteraction> createState() => _AlignInteractionState();
}

class _AlignInteractionState extends CommandInteractionState<AlignInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'ids':
        return stepOf(prompts.selection(
          prompt: prompts.l10n.prompt_select_objects_to_align,
        ));
      case 'source1':
        return stepOf(prompts.point(prompt: prompts.l10n.prompt_specify_first_source));
      case 'dest1':
        final ids = values.value<List<int>>('ids') ?? const <int>[];
        final source1 = values.value<Vec2>('source1');
        if (source1 == null) return const CommandStep.cancel();
        return stepOf(prompts.point(
          prompt: prompts.l10n.prompt_specify_first_dest,
          anchor: source1,
          preview: (cursor) => [
            OverlayLine(source1, cursor),
            ...ghostOf(
              prompts.session.document,
              ids,
              Mat3.align(source1, cursor),
            ),
          ],
        ));
      case 'source2':
        return _optionalPoint(
          prompts,
          prompts.l10n.prompt_specify_second_source_or_enter,
        );
      case 'dest2':
        final source1 = values.value<Vec2>('source1');
        final dest1 = values.value<Vec2>('dest1');
        final source2 = values.value<Vec2>('source2');
        if (source1 == null || dest1 == null || source2 == null) {
          return StepBuilder(widget.session.spec, decl).add(null).build();
        }
        final ids = values.value<List<int>>('ids') ?? const <int>[];
        return stepOf(prompts.point(
          prompt: prompts.l10n.prompt_specify_second_dest,
          anchor: dest1,
          preview: (cursor) => [
            OverlayLine(source1, source2),
            OverlayLine(dest1, cursor),
            ...ghostOf(
              prompts.session.document,
              ids,
              Mat3.align(source1, dest1, source2: source2, dest2: cursor),
            ),
          ],
        ));
      case 'scale':
        final source2 = values.value<Vec2>('source2');
        final dest2 = values.value<Vec2>('dest2');
        if (source2 == null || dest2 == null) return StepBuilder(widget.session.spec, decl).add(false).build();
        return stepOf(prompts.confirm(
          prompt: prompts.l10n.prompt_scale_objects_align,
          defaultValue: false,
        ));
      default:
        return const CommandStep.cancel();
    }
  }

  Future<CommandStep> _optionalPoint(
    InteractionTools prompts,
    String prompt,
  ) async {
    final pick = await prompts.pointOrKeyword(
      prompt: prompt,
      keywords: const [],
    );
    return commandStep(pick == null || !pick.isPoint ? null : pick.point);
  }
}
