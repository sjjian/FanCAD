import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

class ExtensionNameInteraction extends CommandInteractionWidget {
  const ExtensionNameInteraction(super.session, super.tools);

  @override
  CommandInteractionState<ExtensionNameInteraction> createState() => _ExtensionNameInteractionState();
}

class _ExtensionNameInteractionState extends CommandInteractionState<ExtensionNameInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    if (decl.name != 'name') return const CommandStep.skip();
    return stepOf(prompts.text(prompt: prompts.l10n.prompt_extension_name));
  }
}


