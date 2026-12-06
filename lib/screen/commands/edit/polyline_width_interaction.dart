import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

class PolylineWidthInteraction extends CommandInteractionWidget {
  const PolylineWidthInteraction(super.session, super.tools);

  @override
  CommandInteractionState<PolylineWidthInteraction> createState() => _PolylineWidthInteractionState();
}

class _PolylineWidthInteractionState extends CommandInteractionState<PolylineWidthInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'ids':
        return stepOf(prompts.selection(
          prompt: prompts.l10n.prompt_select_plines_width,
        ));
      case 'width':
        final ids = values.value<List<int>>('ids') ?? const <int>[];
        final document = prompts.session.document;
        final first = ids.isEmpty ? null : document.entity(ids.first);
        return stepOf(prompts.number(
          prompt: prompts.l10n.prompt_specify_polyline_width,
          defaultValue: first is PolylineEntity ? first.constantWidth : 0,
        ));
      default:
        return const CommandStep.skip();
    }
  }
}
