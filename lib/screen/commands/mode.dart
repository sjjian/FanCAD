import 'package:fancad_command/fancad_command.dart';

import '../../models/command_session.dart';

/// Whether this step is a local point run rather than one declaration.
///
/// A `points` declaration is collected in a loop only when the command marked
/// it interactive; otherwise it is an API-only array and the session skips it.
bool usesPointRun(CommandSessionModel state) {
  final current = state.current;
  return current != null &&
      current.kind == InputKind.points &&
      current.interactive;
}
