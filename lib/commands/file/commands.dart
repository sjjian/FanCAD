import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command_host.dart';

import 'activate.dart';
import 'close.dart';
import 'dialog.dart';
import 'list.dart';
import 'new_drawing.dart';
import 'open.dart';
import 'open_recent.dart';
import 'save.dart';

/// File-level commands.
///
/// These are the one group that has to reach outside the command context, since
/// opening a file changes which document exists rather than what is in it. They
/// take their host as a constructor argument instead of pretending to be pure,
/// which keeps the dependency visible.
class FileCommands {
  const FileCommands({
    required this.openFile,
    required this.newDocument,
    required this.closeActive,
    required this.saveActive,
    required this.recentFiles,
    this.listSessions,
    this.activeSessionId,
    this.activateDrawing,
    this.chooseSavePath,
    this.host,
  });

  /// Opens a path and makes it the active document.
  final Future<bool> Function(String path) openFile;

  final void Function() newDocument;

  /// Closes the tab that owns [session]. Returns false when it has unsaved
  /// changes.
  final bool Function(DocumentSession session, {bool force}) closeActive;

  /// Writes [session]'s document to [path], or to its own path when null.
  final Future<String?> Function(DocumentSession session, String? path)
  saveActive;

  final List<String> Function() recentFiles;

  /// Open drawing sessions for `file.list`. Production injects the workspace
  /// model's open drawing ids, resolved through [Workspace.session].
  final List<DocumentSession> Function()? listSessions;

  /// Session id of the current drawing, for `file.list`'s `active` flag.
  final String? Function()? activeSessionId;

  /// Brings a drawing to the front. Returns an error message, or null.
  final String? Function(String selector)? activateDrawing;

  /// Override for tests. Production leaves this null and uses [saveFileDialog].
  final Future<String?> Function({String suggestedName})? chooseSavePath;

  /// Shell capabilities for save, close and list.
  final CommandHost? host;

  List<CommandDefinition> all() => [
    FileNewCommand(this),
    FileOpenCommand(this),
    FileSaveCommand(this, host ?? CommandHost.none),
    FileSaveAsCommand(this, host ?? CommandHost.none),
    FileCloseCommand(this, host ?? CommandHost.none),
    FileOpenRecentCommand(this),
    FileListCommand(this, host ?? CommandHost.none),
    FileActivateCommand(this),
  ];

  Future<String?> pickSavePath(String suggestedName) {
    final pick = chooseSavePath ?? saveFileDialog;
    return pick(suggestedName: suggestedName);
  }
}
