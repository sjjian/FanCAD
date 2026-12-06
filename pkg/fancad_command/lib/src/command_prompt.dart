/// How the command line should tell the user to answer.
///
/// This is protocol, not UI copy: a command declares the kind of value it
/// wants, and every host chooses how to present it.
enum CommandPromptKind {
  /// Click the drawing or type a coordinate.
  point,

  /// Click the drawing or type a number. Distance and angle.
  measure,

  /// Type text and press Enter. Names, tags, prompts.
  text,

  /// Type a number. The drawing is not an answer.
  number,

  /// Select objects, or type ids.
  selection,

  /// Pick one of the offered keywords, or type it.
  choice,
}
