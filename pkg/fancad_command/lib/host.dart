/// Host-side command inputs.
///
/// Command authors should import `fancad_command.dart`. A host that runs
/// commands without a person — scripts, AI tool calls, tests — imports this
/// library for the ready-made [HeadlessCommandInput], and gets the protocol
/// declarations from the re-export.
library;

export 'fancad_command.dart';
export 'src/headless_command_input.dart';
export 'src/command_services.dart' show RenderStatsSource;
