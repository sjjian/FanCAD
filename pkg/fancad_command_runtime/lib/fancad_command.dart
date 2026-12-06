/// FanCAD command protocol: registry, host ports and input decoding.
///
/// This package sits above `fancad_core`. It owns no CAD geometry or document
/// state; it only decides how an action is declared, resolved, run and exposed
/// to the command line, plugins and AI tools.
library;

export 'package:fancad_core/fancad_core.dart' show CommandCancelled;

export 'src/command.dart';
export 'src/command_chain.dart';
export 'src/command_context.dart';
export 'src/command_registry.dart';
export 'src/command_services.dart';
export 'src/disposable.dart';
export 'src/input_codec.dart';
export 'src/input_schema.dart';
