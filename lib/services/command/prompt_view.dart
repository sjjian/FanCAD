import 'package:fancad_command/host.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'prompt_view.g.dart';

/// Rebuilds a prompt's host when its state changes.
///
/// Command sessions already rebuild through [CommandView]; this provider is for
/// prompts opened outside a command, such as the block or layer name picker a
/// form asks for. It only republishes [CommandPromptState.view]; the state
/// itself stays owned by the command controller or the workspace.
@riverpod
class PromptView extends _$PromptView {
  @override
  CommandInputView build(CommandPromptState prompt) {
    void onChanged() => state = prompt.view;
    prompt.addListener(onChanged);
    ref.onDispose(() => prompt.removeListener(onChanged));
    return prompt.view;
  }
}
