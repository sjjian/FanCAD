import 'package:fancad_command/host.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'command_runtime.g.dart';

/// The shared command runtime for the current provider container.
///
/// The runtime itself lives in `fancad_command`; this provider only keeps one
/// instance alive. The workbench binds it to [CommandInteractionHost] so the
/// pure runtime can build interactive input and tear down tools.
@Riverpod(keepAlive: true)
CommandRuntime commandRuntime(Ref ref) {
  final runtime = CommandRuntime();
  ref.onDispose(runtime.dispose);
  return runtime;
}

/// The command state the UI renders for one drawing tab.
///
/// This is a thin projection of the cached [CommandController]. It exists so
/// widgets can watch a state slice instead of reaching into the runtime and
/// listening to internal prompt objects.
@Riverpod()
class CommandView extends _$CommandView {
  @override
  CommandState build(String tabId) {
    final runtime = ref.watch(commandRuntimeProvider);
    final controller = runtime.controllerFor(tabId);
    final subscription = controller.changes.listen((next) => state = next);
    ref.onDispose(subscription.cancel);
    return controller.state;
  }
}
