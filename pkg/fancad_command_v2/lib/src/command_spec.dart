import 'package:meta/meta.dart';

import 'input_decl.dart';

/// What a command is and what it asks for.
///
/// Data only. A command declares its spec, and every entry point — the
/// crosshair, the command line, a tool call, a script — reads the same list of
/// inputs. Everything else about the command (how it looks, who may run it,
/// what it changes) is the application's business.
@immutable
class CommandSpec {
  const CommandSpec({
    required this.id,
    required this.title,
    required this.inputs,
    this.category = '',
    this.description = '',
    this.aliases = const [],
  });

  /// Dotted id, for example `draw.circle`.
  final String id;

  /// Name shown in the palette, help and history.
  final String title;

  /// Values the command needs, in the order they are collected.
  final List<InputDecl> inputs;

  final String category;
  final String description;

  /// Extra names accepted on the command line.
  final List<String> aliases;

  @override
  String toString() => 'CommandSpec($id: ${inputs.length} input(s))';
}
