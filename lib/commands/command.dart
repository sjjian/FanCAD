import 'package:fancad_command/fancad_command.dart';

/// A built-in command.
///
/// This is a temporary name kept while command groups are ported to
/// [CommandDefinition] directly. It adds no behavior.
abstract class Command extends CommandDefinition {
  const Command();
}
