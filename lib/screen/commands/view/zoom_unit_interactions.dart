import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

class ZoomWindowInteraction extends CommandInteractionWidget {
  const ZoomWindowInteraction(super.session, super.tools);

  @override
  CommandInteractionState<ZoomWindowInteraction> createState() => _ZoomWindowInteractionState();
}

class _ZoomWindowInteractionState extends CommandInteractionState<ZoomWindowInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'corner1':
        return stepOf(prompts.point(prompt: prompts.l10n.prompt_specify_first_corner));
      case 'corner2':
        final first = values.value<Vec2>('corner1');
        if (first == null) return const CommandStep.cancel();
        return stepOf(prompts.point(
          prompt: prompts.l10n.prompt_specify_opposite_corner,
          anchor: first,
          preview: (cursor) => [OverlayRect(first, cursor)],
        ));
      default:
        return const CommandStep.skip();
    }
  }
}

class UnitsInteraction extends CommandInteractionWidget {
  const UnitsInteraction(super.session, super.tools);

  @override
  CommandInteractionState<UnitsInteraction> createState() => _UnitsInteractionState();
}

class _UnitsInteractionState extends CommandInteractionState<UnitsInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    if (decl.name != 'units') return const CommandStep.skip();
    final current = prompts.session.document.insUnits.label;
    return stepOf(prompts.text(
      prompt: prompts.l10n.prompt_enter_units(current),
      defaultValue: current,
    ));
  }
}
