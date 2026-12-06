import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// Three points, with the growing circle previewed as soon as two are known.
class Circle3pInteraction extends CommandInteractionWidget {
  const Circle3pInteraction(super.session, super.tools);

  @override
  CommandInteractionState<Circle3pInteraction> createState() => _Circle3pInteractionState();
}

class _Circle3pInteractionState extends CommandInteractionState<Circle3pInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'first':
        return stepOf(prompts.point(
          prompt: prompts.l10n.prompt_specify_first_on_circle,
        ));
      case 'second':
        final first = values.value<Vec2>('first')!;
        return stepOf(prompts.point(
          prompt: prompts.l10n.prompt_specify_second_on_circle,
          anchor: first,
          markers: [first],
          preview: (cursor) => [OverlayLine(first, cursor)],
        ));
      case 'third':
        final first = values.value<Vec2>('first')!;
        final second = values.value<Vec2>('second')!;
        return stepOf(prompts.point(
          prompt: prompts.l10n.prompt_specify_third_on_circle,
          anchor: second,
          markers: [first, second],
          preview: (cursor) {
            final circle = EditOperations.circleThrough(first, second, cursor);
            if (circle == null) return [OverlayLine(first, second)];
            return [
              OverlayArc(center: circle.center, radius: circle.radius),
              OverlayLine(first, second, dashed: true),
            ];
          },
        ));
      default:
        return const CommandStep.cancel();
    }
  }
}
