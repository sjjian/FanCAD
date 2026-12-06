import 'package:meta/meta.dart';

/// The kind of value one step asks for.
///
/// This is the convention's whole vocabulary: a command names a kind and a
/// host decides how to collect it. The kinds match the values the application
/// already moves over the wire, so a step declaration and a tool call cannot
/// describe two different shapes.
enum InputKind {
  /// One coordinate.
  point,

  /// A run of vertices, also used by a rectangular window.
  points,

  /// A distance or radius.
  distance,

  /// An angle in degrees.
  angle,

  /// A real number.
  number,

  /// A whole number.
  integer,

  /// Free text.
  text,

  /// One of a closed set of words.
  keyword,

  /// A yes or no.
  confirm,

  /// A set of entity ids.
  selection,

  /// One entity id.
  entity,

  /// Two corners.
  window,

  /// An arbitrary JSON payload for plugin-defined parameters.
  json,
}

/// One value a command needs.
///
/// A declaration, not a prompt: [prompt] is a copy key the host resolves, and
/// [from] names an earlier input the value is measured from. Nothing here
/// knows how the value is collected, validated or displayed.
@immutable
class InputDecl {
  const InputDecl({
    required this.kind,
    required this.name,
    this.from,
    this.required = true,
    this.defaultValue,
    this.prompt,
    this.description = '',
    this.options = const [],
    this.handOff = false,
    this.interactive = false,
  });

  /// What the value is.
  final InputKind kind;

  /// Parameter name. Stable across the command line, tools and the schema.
  final String name;

  /// Name of the earlier input this one is measured from.
  ///
  /// `CIRCLE`'s radius is measured from its centre, so the second step names
  /// the first. Null means the value stands alone.
  final String? from;

  /// Whether a caller must supply it and a person must answer it.
  final bool required;

  /// Value used when the caller leaves it out.
  final Object? defaultValue;

  /// Copy key for the step's wording, resolved by the host.
  final String? prompt;

  /// Stable explanation used by help and schemas.
  final String description;

  /// The words a [InputKind.keyword] step accepts.
  final List<String> options;

  /// Whether an omitted value may be handed to the crosshair by a caller that
  /// is allowed to ask a person (an assistant run), instead of falling to the
  /// command's default.
  ///
  /// Geometry is the usual case: an AI POLYLINE with no vertices should open
  /// the point tool, while an omitted text style must not stop the command.
  final bool handOff;

  /// Whether a person is asked for this value even when it is optional.
  ///
  /// Not part of the tool schema. A caller that is not the user still uses the
  /// declaration's default, so an omitted optional value never blocks a tool
  /// call.
  final bool interactive;

  @override
  String toString() =>
      'InputDecl($name: ${kind.name}${required ? '' : '?'}'
      '${from == null ? '' : ' from $from'})';
}
