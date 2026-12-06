/// How risky an operation is, which decides whether a caller that is not the
/// user may run it unattended.
enum CommandRisk {
  /// Reads only. Safe to run without asking.
  readOnly,

  /// Creates or edits geometry. Undoable, so it runs then reports.
  edit,

  /// Deletes data, writes files, or touches settings. Requires confirmation
  /// when the caller is not the user.
  destructive;

  /// Whether a call at this risk must be confirmed before it runs.
  ///
  /// Every non-user caller gates on this and only on this: chat, MCP and plugin
  /// scripts all ask the same question, so the answer lives here instead of
  /// being spelled out three times. What each caller does with a "no" still
  /// differs — chat and MCP wait for a card or prompt, a script is refused —
  /// but none of them may silently run a destructive call.
  bool get needsConfirmation => this == CommandRisk.destructive;
}

/// Whether an operation is offered to the AI and MCP capability catalog.
///
/// AI chat and MCP read one catalog, so this is a single in-or-out decision,
/// not a per-audience one. Approval is a separate axis and comes from
/// [CommandRisk], not from here: a destructive operation waits for the user
/// wherever it is called from.
enum AiExposure {
  /// Reachable through `fancad` / `extensions` / `perf` as a `path`.
  tool,

  /// Available in the app, and left out of the AI and MCP catalog.
  ///
  /// Only `extensions.run`, which evaluates unsaved source, is here. Chat runs
  /// unsaved code through its own `exec` tool and MCP has no equivalent, so the
  /// command stays out of the catalog rather than being advertised and
  /// refused. Saving, deleting and running a saved extension are ordinary
  /// [tool] commands whose [CommandRisk.destructive] asks for approval.
  hostOnly,
}
