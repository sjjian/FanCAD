import 'package:meta/meta.dart';

import 'command_spec.dart';

/// The values collected for one run.
///
/// [values] holds the declared inputs, in declaration order; how many are there
/// says which input comes next. [extras] holds values a command's interaction
/// collected but did not advertise — the vertices of a multi-segment LINE, the
/// origins of a continued dimension. They are deliberately out of the schema:
/// a tool call supplies the declared parameters and the command derives the
/// same result from them.
@immutable
class CommandRun {
  const CommandRun(this.spec, [this.values = const {}, this.extras = const {}]);

  final CommandSpec spec;

  /// Declared values, keyed by [InputDecl.name].
  final Map<String, Object?> values;

  /// Interaction-only values, keyed by whatever the command and its screen
  /// interaction agreed on.
  final Map<String, Object?> extras;

  /// The answer for [name], or null when it has not been collected.
  T? value<T>(String name) => values[name] as T?;

  /// Whether [name] already has an answer.
  bool has(String name) => values.containsKey(name);

  /// An interaction-only value, or null.
  T? extra<T>(String name) => extras[name] as T?;

  /// Whether an interaction-only value is present.
  bool hasExtra(String name) => extras.containsKey(name);

  @override
  String toString() =>
      'CommandRun(${spec.id}: ${values.length}/${spec.inputs.length})';
}
