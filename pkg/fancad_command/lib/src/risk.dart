/// How risky a command is, which decides whether a caller that is not the user
/// may run it unattended.
enum CommandRisk {
  /// Reads only. Safe to run without asking.
  readOnly,

  /// Creates or edits geometry. Undoable, so it runs then reports.
  edit,

  /// Deletes data, writes files, or touches settings. Requires confirmation
  /// when the caller is not the user.
  destructive;

  bool get needsConfirmation => this == CommandRisk.destructive;
}

/// Whether a command is offered to the AI and MCP capability catalog.
enum AiExposure {
  /// Reachable through `fancad` / `extensions` / `perf` as a `path`.
  tool,

  /// Available in the app, and left out of the AI and MCP catalog.
  hostOnly,
}
