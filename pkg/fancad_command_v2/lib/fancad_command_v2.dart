/// FanCAD command convention.
///
/// Four declarations: what kind of value an input is, what one input asks for,
/// what a command declares, and what one run has collected. Nothing else lives
/// here — no behaviour, no host, no context, no result. A command is a spec
/// plus an effect, and the effect belongs to the application.
library;

export 'src/command_run.dart';
export 'src/command_step.dart';
export 'src/command_spec.dart';
export 'src/input_decl.dart';
