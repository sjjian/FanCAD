/// FanCAD command protocol.
///
/// One declaration, one definition and one run:
///
/// * [CommandSpec] says what a command is and which values it needs.
/// * [CommandDefinition] adds the effect and the host-facing metadata.
/// * [CommandRun] carries the values one call collected.
///
/// The package also owns the registry, the chain that applies values, the
/// input codec shared by the command line and tool calls, and the narrow host
/// ports a command may use. It imports no Flutter code and no app code.
library;

export 'package:fancad_core/fancad_core.dart' show CommandCancelled;

export 'src/runtime/command_chain.dart';
export 'src/runtime/command_context.dart';
export 'src/runtime/command_definition.dart';
export 'src/runtime/command_registry.dart';
export 'src/runtime/command_result.dart';
export 'src/runtime/command_risk.dart';
export 'src/runtime/command_services.dart';
export 'src/runtime/disposable.dart';
export 'src/runtime/input_codec.dart';
export 'src/runtime/input_schema.dart';
export 'src/spec/command_run.dart';
export 'src/spec/command_spec.dart';
export 'src/spec/command_step.dart';
export 'src/spec/input_decl.dart';
