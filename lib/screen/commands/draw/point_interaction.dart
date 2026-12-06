import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../widgets/interaction/command_interaction_widget.dart';
import '../../widgets/interaction/interaction_tools.dart';

/// Asks for the point and previews it under the cursor before the click.
class PointInteraction extends CommandInteractionWidget {
  const PointInteraction(super.session, super.tools);

  @override
  CommandInteractionState<PointInteraction> createState() =>
      _PointInteractionState();
}

class _PointInteractionState
    extends CommandInteractionState<PointInteraction> {
  @override
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) => stepOf(
    prompts.point(
      prompt: prompts.l10n.prompt_specify_a_location,
      preview: (cursor) => [OverlayPoint(cursor)],
    ),
  );
}
