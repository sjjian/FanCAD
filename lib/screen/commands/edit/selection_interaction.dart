import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../../../l10n/l10n.dart';

import '../../widgets/interaction/command_interaction_widget.dart';
import '../../widgets/interaction/interaction_tools.dart';

/// A single selection step, used by the commands whose whole input is which
/// objects to act on.
class SelectionPromptInteraction extends CommandInteractionWidget {
  const SelectionPromptInteraction(
    super.session,
    super.tools, {
    required this.prompt,
    this.single = false,
    this.clearFirst = false,
  });

  final String Function(AppLocalizations l10n) prompt;
  final bool single;
  final bool clearFirst;

  @override
  CommandInteractionState<SelectionPromptInteraction> createState() =>
      _SelectionPromptInteractionState();
}

class _SelectionPromptInteractionState
    extends CommandInteractionState<SelectionPromptInteraction> {
  @override
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) {
    if (decl.name != 'ids') {
      return Future.value(const CommandStep.skip());
    }
    return stepOf(
      prompts.selection(
        prompt: widget.prompt(prompts.l10n),
        single: widget.single,
        clearFirst: widget.clearFirst,
      ),
    );
  }
}

/// Leaves every declared value to the caller's default, used when a command
/// only ever reads arguments and does not ask a person anything.
class NoPromptInteraction extends CommandInteractionWidget {
  const NoPromptInteraction(super.session, super.tools);

  @override
  CommandInteractionState<NoPromptInteraction> createState() =>
      _NoPromptInteractionState();
}

class _NoPromptInteractionState
    extends CommandInteractionState<NoPromptInteraction> {
  @override
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) => Future.value(const CommandStep.skip());
}
