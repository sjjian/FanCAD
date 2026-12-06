import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// Two diameters, then centres until the user stops, previewing the ring.
class DonutInteraction extends CommandInteractionWidget {
  const DonutInteraction(super.session, super.tools);

  @override
  CommandInteractionState<DonutInteraction> createState() => _DonutInteractionState();
}

class _DonutInteractionState extends CommandInteractionState<DonutInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'inside':
        return stepOf(prompts.number(
          prompt: prompts.l10n.prompt_specify_inside_diameter,
          defaultValue: 0,
        ));
      case 'outside':
        return stepOf(prompts.number(
          prompt: prompts.l10n.prompt_specify_outside_diameter,
        ));
      case 'center':
        final inside = values.value<double>('inside')!;
        final outside = values.value<double>('outside')!;
        final innerR = (inside < outside ? inside : outside) / 2;
        final outerR = (inside < outside ? outside : inside) / 2;
        final centers = <Vec2>[];
        while (true) {
          final center = await prompts.point(
            prompt: prompts.l10n.prompt_specify_center_of_donut,
            finishable: true,
            preview: (cursor) => [
              OverlayArc(center: cursor, radius: outerR),
              if (innerR > 0) OverlayArc(center: cursor, radius: innerR),
            ],
          );
          if (center == null) break;
          centers.add(center);
        }
        if (centers.isEmpty) return const CommandStep.cancel();
        return StepBuilder(widget.session.spec, decl)
            .add(centers.first)
            .extra('centers', List<Vec2>.unmodifiable(centers))
            .build();
      default:
        return const CommandStep.cancel();
    }
  }
}
