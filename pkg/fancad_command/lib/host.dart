/// Host-side command inputs.
///
/// Command authors should import `fancad_command.dart`. A host that runs
/// commands without a person — scripts, AI tool calls, tests — imports this
/// library for [HeadlessCommandInput] and [RenderStatsSource], and gets the
/// protocol declarations from the re-export.
library;

export 'fancad_command.dart';
export 'src/command_input_headless.dart' show HeadlessCommandInput;
export 'src/command_services.dart' show RenderStatsSource;
