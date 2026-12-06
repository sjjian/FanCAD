import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../../commands/edit/helpers.dart';
import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

class StretchInteraction extends CommandInteractionWidget {
  const StretchInteraction(super.session, super.tools);

  @override
  CommandInteractionState<StretchInteraction> createState() => _StretchInteractionState();
}

class _StretchInteractionState extends CommandInteractionState<StretchInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'corner1':
        return stepOf(prompts.point(
          prompt: prompts.l10n.prompt_specify_crossing_first_corner,
        ));
      case 'corner2':
        final first = values.value<Vec2>('corner1');
        if (first == null) return const CommandStep.cancel();
        return stepOf(prompts.point(
          prompt: prompts.l10n.prompt_specify_opposite_corner,
          anchor: first,
          preview: (cursor) => [OverlayRect(first, cursor, crossing: true)],
        ));
      case 'ids':
        final first = values.value<Vec2>('corner1');
        final second = values.value<Vec2>('corner2');
        if (first == null || second == null) return StepBuilder(widget.session.spec, decl).add(null).build();
        final window = Bounds2.fromCorners(first, second);
        final selected = prompts.session.selection.ids;
        final ids = selected.isNotEmpty
            ? selected.toList()
            : prompts.session.document.queryVisible(window);
        return StepBuilder(widget.session.spec, decl).add(ids).build();
      case 'from':
        return stepOf(prompts.point(prompt: prompts.l10n.prompt_specify_base_point));
      case 'to':
        final first = values.value<Vec2>('corner1');
        final second = values.value<Vec2>('corner2');
        final from = values.value<Vec2>('from');
        if (first == null || second == null || from == null) return const CommandStep.cancel();
        final window = Bounds2.fromCorners(first, second);
        final ids = values.value<List<int>>('ids') ?? const <int>[];
        return stepOf(prompts.point(
          prompt: prompts.l10n.prompt_specify_second_point,
          anchor: from,
          preview: (cursor) {
            final delta = cursor - from;
            final document = prompts.session.document;
            return <OverlayShape>[
              OverlayLine(from, cursor),
              OverlayRect(first, second, crossing: true),
              for (final id in ids)
                if (document.entity(id) case final CadEntity entity)
                  if (EditOperations.stretch(entity, window, delta)
                      case final CadEntity stretched)
                    ...editOutline(document, stretched),
            ];
          },
        ));
      default:
        return const CommandStep.cancel();
    }
  }
}
