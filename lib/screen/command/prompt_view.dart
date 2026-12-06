import 'package:fancad_command/host.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../models/command_line.dart';
import '../../services/command/command_runtime.dart';
import '../../services/command_line.dart';
import '../../services/workspace.dart';

part 'prompt_view.g.dart';

/// What a host sees of one prompt: the message waiting and the field state.
typedef PromptSnapshot = ({CommandInputView input, CommandPromptView? prompt});

/// Rebuilds a prompt's host when its state changes.
///
/// Command sessions already rebuild through [CommandView]; this provider is for
/// prompts opened outside a command, such as the block or layer name picker a
/// form asks for. It only republishes [CommandPromptState.view] and
/// [CommandPromptState.prompt]; the state itself stays owned by the command
/// controller or the workspace.
@riverpod
class PromptView extends _$PromptView {
  @override
  PromptSnapshot build(CommandPromptState prompt) {
    void onChanged() => state = (input: prompt.view, prompt: prompt.prompt);
    prompt.addListener(onChanged);
    ref.onDispose(() => prompt.removeListener(onChanged));
    return (input: prompt.view, prompt: prompt.prompt);
  }
}

/// The prompt waiting on the command line, derived from its pending request.
///
/// Production prompts also live in a prompt state. This covers direct
/// command-line requests, such as a test or a scripted host, without storing a
/// second copy of the prompt.
@riverpod
CommandPromptModel? pendingPrompt(Ref ref) {
  // The pending request bumps its epoch when it starts and finishes, so the
  // host rebuilds without storing the prompt itself in the model.
  ref.watch(commandLineNotifierProvider.select((state) => state.promptEpoch));
  return ref.read(commandLineNotifierProvider.notifier).activePrompt;
}

/// Whether [tabId] is waiting for an answer right now.
///
/// Command prompts publish through the controller. Form prompts have no
/// command, so the pending request is the reactive signal that makes this
/// provider recompute when the form prompt opens, closes or is replaced.
@riverpod
bool promptAwaiting(Ref ref, String tabId) {
  final command = ref.watch(commandViewProvider(tabId));
  if (command is CommandRunning && command.prompt != null) return true;
  ref.watch(pendingPromptProvider);
  final workspace = ref.read(workspaceNotifierProvider.notifier);
  return workspace.commandLine.isAwaitingInput ||
      workspace.promptControlsFor(tabId)?.prompt != null;
}
