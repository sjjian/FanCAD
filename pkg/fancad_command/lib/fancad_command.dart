/// FanCAD command protocol.
///
/// A command is a declaration plus one call:
///
/// * [CommandSpec] says what a command is and which parameters it needs.
/// * [CommandDefinition] adds the effect.
/// * A caller supplies the parameters and consumes the [CommandResult].
///
/// The package owns the registry, the parameter codec and the JSON schema. It
/// has no interaction flow, no host context and no session state. It imports
/// no Flutter code and no app code.
library;

export 'package:fancad_core/fancad_core.dart' show CommandCancelled;

export 'src/codec.dart';
export 'src/command.dart';
export 'src/params.dart';
export 'src/registry.dart';
export 'src/result.dart';
export 'src/risk.dart';
export 'src/schema.dart';
