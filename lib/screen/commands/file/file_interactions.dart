import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// Prompts for the recent file path as text; the menu still offers the list.
class OpenRecentInteraction extends CommandInteractionWidget {
  const OpenRecentInteraction(super.session, super.tools);

  @override
  CommandInteractionState<OpenRecentInteraction> createState() => _OpenRecentInteractionState();
}

class _OpenRecentInteractionState extends CommandInteractionState<OpenRecentInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    if (decl.name != 'path') return const CommandStep.skip();
    return stepOf(prompts.text(prompt: prompts.l10n.prompt_open_recent));
  }
}
