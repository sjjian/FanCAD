import 'dart:async';

import 'package:fancad_command/host.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'command_session.dart';
import 'input_state.dart';
import 'interactive_input.dart';
import 'selection_step.dart';

part 'command_runtime.g.dart';

/// The app-side cache of one [CommandController] per open drawing tab.
///
/// The controller itself lives in `fancad_command`: it owns the session
/// lifecycle and the observable [CommandState]. This runtime only caches the
/// controllers and supplies the host pieces (input, tools, command line) they
/// cannot own. Switching drawings therefore only switches which cached
/// controller state the UI renders.
class CommandRuntime implements CommandControllerHost {
  CommandRuntime(this._ref);

  final Ref _ref;
  final Map<String, CommandController> _controllers = {};
  final Map<String, ToolController> _tools = {};
  CommandSessionHost? _host;
  ToolController? Function(String tabId)? _toolFor;
  int _nextInputId = 0;

  /// Connects the runtime to the workspace that provides command services.
  ///
  /// [toolFor] covers prompts opened outside a running command, such as the
  /// form name picker. Commands pass their own tool with [run] or [attach].
  void bind(
    CommandSessionHost host, {
    ToolController? Function(String tabId)? toolFor,
  }) {
    _host = host;
    _toolFor = toolFor;
  }

  CommandSessionHost get _boundHost {
    final host = _host;
    if (host == null) {
      throw StateError('CommandRuntime is not bound to a workspace.');
    }
    return host;
  }

  /// The controller cached for [tabId], created on first use.
  CommandController controllerFor(String tabId) {
    final existing = _controllers[tabId];
    if (existing != null) return existing;
    final controller = CommandController(tabId: tabId, host: this);
    _controllers[tabId] = controller;
    return controller;
  }

  /// The controller for [tabId] when one was already created.
  CommandController? controllerIfAny(String tabId) => _controllers[tabId];

  /// Allocates the high-frequency prompt state for one command session.
  ///
  /// A prompt id is never reused, so a late keystroke from a finished command
  /// cannot write into the next prompt on the same tab.
  InputState newInputState(String tabId) {
    final id = '$tabId#${_nextInputId++}';
    return _ref.read(inputStateProvider(id).notifier);
  }

  /// The prompt controls a tab is using, if it is waiting on one.
  CommandPromptControls? promptControlsFor(String tabId) =>
      controllerIfAny(tabId)?.promptControls;

  /// The prompt a tab is waiting on, or null when it is idle.
  InteractiveCommandInput? inputFor(String tabId) =>
      controllerIfAny(tabId)?.input as InteractiveCommandInput?;

  /// The object-selection step a tab is waiting on, or null.
  SelectionStep? selectionStepFor(String tabId) =>
      inputFor(tabId)?.selectionStep;

  /// The command hub's live input state for a tab, or null when it is idle.
  InputState? inputStateFor(String tabId) => inputFor(tabId)?.inputState;

  /// The command a tab is running, or null when it is idle.
  String? runningFor(String tabId) {
    final state = controllerIfAny(tabId)?.state;
    return state is CommandRunning ? state.commandId : null;
  }

  /// The command an empty Enter repeats on [tabId], or null.
  String? lastCommandFor(String tabId) => controllerIfAny(tabId)?.lastCommandId;

  /// Restores the command an empty Enter repeats on [tabId].
  void setLastCommand(String tabId, String? commandId) {
    controllerFor(tabId).setLastCommand(commandId);
  }

  /// Starts [descriptor] on [session], superseding that tab's previous command.
  Future<CommandResult> run({
    required CommandDescriptor descriptor,
    required DocumentSession session,
    required ToolController tools,
    Map<String, Object?> args = const {},
    ChangeSource source = ChangeSource.user,
  }) {
    _tools[session.id] = tools;
    return controllerFor(
      session.id,
    ).run(descriptor: descriptor, session: session, args: args, source: source);
  }

  /// Registers [input] as [session]'s prompt without running a command.
  CommandController attach({
    required CommandDescriptor descriptor,
    required DocumentSession session,
    required ToolController tools,
    required InteractiveCommandInput input,
    ChangeSource source = ChangeSource.user,
  }) {
    _tools[session.id] = tools;
    final controller = controllerFor(session.id);
    controller.attach(descriptor: descriptor, input: input, source: source);
    controller.bindPromptControls(input.inputState);
    return controller;
  }

  /// Clears an attached session after its caller finished the command.
  void end(CommandController controller) => controller.end();

  /// Cancels the command waiting on [tabId] without touching its neighbours.
  void cancel(String tabId, [String reason = 'Cancelled']) {
    controllerIfAny(tabId)?.cancel(reason);
  }

  /// Drops everything belonging to a closed tab, including its repeat history.
  void removeTab(String tabId) {
    final controller = _controllers.remove(tabId);
    _tools.remove(tabId);
    controller?.dispose();
  }

  @override
  CommandRegistry get commandRegistry => _boundHost.commandRegistry;

  @override
  CommandServices get commandServices => _boundHost.commandServices;

  @override
  CommandInput createInput({
    required CommandController controller,
    required CommandDescriptor descriptor,
    required DocumentSession session,
    required CommandArgs args,
    required List<CommandParam> params,
  }) {
    final tools = _tools[session.id] ?? _toolFor?.call(session.id);
    if (tools == null) {
      throw StateError('No tool controller for ${session.id}.');
    }
    final input = InteractiveCommandInput(
      sessionId: session.id,
      tools: tools,
      commandLine: _boundHost.commandLine,
      args: args,
      inputState: newInputState(session.id),
      params: params,
      controller: controller,
    );
    controller.bindPromptControls(input.inputState);
    return input;
  }

  @override
  void cancelPrompt(String tabId, String reason) {
    _boundHost.commandLine.cancelPendingFor(tabId, reason);
  }

  @override
  void cancelTools(String tabId) {
    _tools[tabId]?.cancel();
  }

  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    _controllers.clear();
    _tools.clear();
  }
}

/// The shared command runtime for the current provider container.
@Riverpod(keepAlive: true)
CommandRuntime commandRuntime(Ref ref) {
  final runtime = CommandRuntime(ref);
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
