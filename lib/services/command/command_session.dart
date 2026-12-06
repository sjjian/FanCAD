import 'package:fancad_command/fancad_command.dart';

import '../command_line.dart';

/// Workspace capabilities a command session needs while it runs.
///
/// The runtime deliberately knows nothing about tabs, dialogs or panels. It only
/// runs one command against the document it is handed and reports the result
/// back to the workspace.
abstract class CommandSessionHost {
  CommandRegistry get commandRegistry;
  CommandLineNotifier get commandLine;
  CommandServices get commandServices;
}
