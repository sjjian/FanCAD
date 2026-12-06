import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../models/command_line.dart';
import '../../../services/command/command_runs.dart';
import '../../../services/command_line.dart';

part 'prompt_view.g.dart';

/// Republishes a prompt's field state as a provider value.
///
/// [CommandPromptState] is a plain object owned by the command run or by a
/// form prompt, so it cannot be watched directly. This provider follows its
/// listener and hands the field text, candidates and Enter state to the UI.
@riverpod
class CommandPromptInput extends _$CommandPromptInput {
  @override
  CommandInputView build(CommandPromptState prompt) {
    void onChanged() => state = prompt.view;
    prompt.addListener(onChanged);
    ref.onDispose(() => prompt.removeListener(onChanged));
    return prompt.view;
  }
}

/// The prompt the active tab is answering, or null when nothing is waiting.
///
/// Command prompts and form prompts both register a pending request with the
/// command line, so this one value is the question the user sees. The answer
/// side — text, candidates, Enter — is [CommandPromptInput].
@riverpod
CommandPromptModel? pendingPrompt(Ref ref) =>
    ref.watch(commandLineNotifierProvider.select((state) => state.prompt));
