import 'package:fancad_command/host.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../services/command/command_runtime.dart';

import '../../services/workspace.dart';
import 'interactive_input.dart';

/// Connects the pure command runtime to the desktop interaction layer.
///
/// The runtime lives in `fancad_command`; this host supplies the pieces that
/// need the canvas and command line: the tools of a tab, the interactive input
/// implementation and prompt cancellation. It is bound once by the workbench,
/// or by a test harness that drives commands without a widget tree.
class CommandInteractionHost implements CommandControllerHost {
  CommandInteractionHost(this.workspace);

  final WorkspaceNotifier workspace;

  @override
  CommandRegistry get commandRegistry => workspace.commands;

  @override
  CommandServices get commandServices => workspace;

  @override
  CommandInput createInput({
    required CommandController controller,
    required CommandDescriptor descriptor,
    required DocumentSession session,
    required CommandArgs args,
    required List<CommandParam> params,
  }) {
    final tab = _tabFor(session);
    return InteractiveCommandInput(
      sessionId: session.id,
      tools: tab.tools,
      commandLine: workspace.commandLine,
      args: args,
      params: params,
      controller: controller,
    );
  }

  @override
  void cancelPrompt(String tabId, String reason) {
    workspace.commandLine.cancelPendingFor(tabId, reason);
  }

  @override
  void cancelTools(String tabId) {
    workspace.tabForSessionId(tabId)?.tools.cancel();
  }

  DocumentTab _tabFor(DocumentSession session) {
    final tab = workspace.tabForSession(session);
    if (tab != null) return tab;
    final active = workspace.active;
    if (active != null) return active;
    throw StateError('No drawing tab for ${session.id}.');
  }
}
