import 'package:fancad_core/fancad_core.dart';

import 'command.dart';
import 'command_controller.dart';
import 'command_input.dart';
import 'command_prompt_state.dart';
import 'command_services.dart';
import 'command_state.dart';
import 'command_registry.dart';

/// Caches one [CommandController] per drawing tab and runs commands through it.
///
/// This is the pure-Dart runtime. It owns controller lifecycle, repeat history
/// and the observable state; a host binds the pieces that need Flutter, render
/// state or a command line: building the input, cancelling prompts and tearing
/// down tools. The same runtime serves the desktop shell and tests.
class CommandRuntime implements CommandControllerHost {
  CommandControllerHost? _host;

  final Map<String, CommandController> _controllers = {};

  /// Connects the runtime to the application host that supplies input and
  /// tool teardown. Commands cannot run until this is called.
  void bind(CommandControllerHost host) {
    _host = host;
  }

  CommandControllerHost get _boundHost {
    final host = _host;
    if (host == null) {
      throw StateError('CommandRuntime is not bound to a host.');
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

  /// The prompt controls a tab is using, if it is waiting on one.
  CommandPromptState? promptControlsFor(String tabId) =>
      controllerIfAny(tabId)?.promptControls;

  /// The input of the running command on [tabId], or null when it is idle.
  CommandInput? inputFor(String tabId) => controllerIfAny(tabId)?.input;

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
    Map<String, Object?> args = const {},
    ChangeSource source = ChangeSource.user,
  }) => controllerFor(
    session.id,
  ).run(descriptor: descriptor, session: session, args: args, source: source);

  /// Registers [input] as [session]'s prompt without running a command.
  CommandController attach({
    required CommandDescriptor descriptor,
    required DocumentSession session,
    required CommandInput input,
    ChangeSource source = ChangeSource.user,
  }) {
    final controller = controllerFor(session.id);
    controller.attach(descriptor: descriptor, input: input, source: source);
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
    _controllers.remove(tabId)?.dispose();
  }

  /// Releases every cached controller.
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    _controllers.clear();
    _host = null;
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
  }) => _boundHost.createInput(
    controller: controller,
    descriptor: descriptor,
    session: session,
    args: args,
    params: params,
  );

  @override
  void cancelPrompt(String tabId, String reason) =>
      _boundHost.cancelPrompt(tabId, reason);

  @override
  void cancelTools(String tabId) => _boundHost.cancelTools(tabId);
}
