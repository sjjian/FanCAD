import 'package:fancad/fancad.dart';
import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad/screen/commands/interactions.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'interaction_presenter.dart';

/// The command running on the workspace's active tab, if any.
String? runningCommandOf(Workspace workspace) {
  final activeId = workspace.state.activeSessionId;
  return activeId == null ? null : workspace.commandRuns.runningFor(activeId);
}

/// Headless [WorkspaceNotifier] with built-in commands and drawing codecs.
///
/// This is the same entry point a plugin or an AI tool call takes, so tests
/// that go through [run] are the closest thing to a contract for "can the
/// assistant actually draw". Running them headlessly also proves the
/// commands hold no hidden dependency on a widget tree.
class Headless {
  Headless({
    SettingsStore? settings,
    FileCommands Function(WorkspaceNotifier workspace)? files,
    bool document = true,
    List<Override> overrides = const [],
  }) : settings = settings ?? SettingsStore.inMemory() {
    container = ProviderContainer(
      overrides: [
        settingsProvider.overrideWithValue(this.settings),
        drawingFilesProvider.overrideWithValue(const DrawingFileService()),
        if (files != null)
          workspaceFileCommandsOverrideProvider.overrideWithValue(files),
        ...overrides,
      ],
    );
    addTearDown(container.dispose);
    workspace = container.read(workspaceNotifierProvider.notifier);
    registerScreenInteractions();
    bindHeadlessPresenter(workspace);
    if (document) workspace.newDocument();
  }

  final SettingsStore settings;
  late final ProviderContainer container;
  late final WorkspaceNotifier workspace;

  CadDocument get document => workspace.active!.document;

  Future<CommandResult> run(
    String id, [
    Map<String, Object?> args = const {},
  ]) => workspace.runHeadless(id, args: args);

  /// Draws a line and returns its id, failing the test if it did not work.
  Future<int> drawLine(double x1, double y1, double x2, double y2) async {
    final result = await run('draw.line', {
      'start': [x1, y1],
      'end': [x2, y2],
    });
    expect(result.status, CommandStatus.ok, reason: result.message);
    return (result.data!['ids']! as List).first as int;
  }
}
