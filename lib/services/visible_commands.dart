import 'package:fancad_command_runtime/fancad_command.dart';

import '../l10n/l10n.dart';
import '../models/command_entry.dart';

/// Decides which registered commands the UI offers.
///
/// This is product policy, so it lives in the app layer rather than in
/// `CommandDescriptor`. Execution, MCP and AI still use the full registry.
abstract interface class CommandVisibilityPolicy {
  bool isVisible(CommandDescriptor descriptor);
}

/// Hides the command groups that are being redesigned.
///
/// The commands stay registered and executable by full id or alias; they only
/// disappear from the hub suggestions, the command list and the last-used row.
class DefaultCommandVisibilityPolicy implements CommandVisibilityPolicy {
  const DefaultCommandVisibilityPolicy();

  static const Set<String> hiddenIds = {'edit.stretch', 'print.export'};

  static const List<String> hiddenPrefixes = ['query.', 'layout.'];

  @override
  bool isVisible(CommandDescriptor descriptor) {
    if (hiddenIds.contains(descriptor.id)) return false;
    for (final prefix in hiddenPrefixes) {
      if (descriptor.id.startsWith(prefix)) return false;
    }
    return true;
  }
}

/// The UI-facing view of the command registry.
///
/// Use [all], [search] and [shown] for anything the user browses. Use
/// [findForExecution] or [parseForExecution] for execution, which still allow
/// hidden commands by full id but reject their aliases and titles. Use [find]
/// only to inspect a descriptor regardless of visibility.
///
/// This is not a catalog of capabilities — that is `OperationCatalog` in
/// `fancad_ops`, which backs AI and MCP. It is the registry with the product's
/// visibility policy applied.
class VisibleCommands {
  VisibleCommands(
    this.registry, {
    this.policy = const DefaultCommandVisibilityPolicy(),
  });

  final CommandRegistry registry;
  final CommandVisibilityPolicy policy;

  bool isVisible(CommandDescriptor descriptor) => policy.isVisible(descriptor);

  /// Every visible command, in registration order.
  List<CommandEntry> get all => [
    for (final descriptor in registry.all)
      if (policy.isVisible(descriptor)) _entryOf(descriptor),
  ];

  /// Visible matches for the hub and command-list search.
  ///
  /// The registry scores against every command so a hidden command cannot
  /// consume one of the visible slots, then the policy filters the result.
  List<CommandEntry> search(
    String query,
    AppLocalizations l10n, {
    int limit = 60,
  }) {
    final matches = searchCommandsLocalized(
      registry,
      query,
      l10n,
      limit: registry.all.length,
    );
    return [
      for (final descriptor in matches)
        if (policy.isVisible(descriptor)) _entryOf(descriptor),
    ].take(limit).toList();
  }

  /// The command [commandId] names when the UI may show it, otherwise null.
  ///
  /// The caller supplies the id because "last used" belongs to a drawing tab,
  /// not to the registry: two tabs each repeat their own last command. This
  /// class only decides whether that command is visible.
  CommandEntry? shown(String? commandId) {
    if (commandId == null) return null;
    final descriptor = registry.find(commandId);
    if (descriptor == null || !policy.isVisible(descriptor)) return null;
    return _entryOf(descriptor);
  }

  /// Resolves a command for inspection, including hidden commands.
  CommandEntry? find(String idOrAlias) {
    final descriptor = registry.find(idOrAlias);
    return descriptor == null ? null : _entryOf(descriptor);
  }

  /// Registry changes, for panels that rebuild when commands come and go.
  Stream<void> get changes => registry.changes.map((_) {});

  CommandEntry _entryOf(CommandDescriptor descriptor) => CommandEntry(
    id: descriptor.id,
    title: descriptor.title,
    category: descriptor.category,
    description: descriptor.description,
    aliases: descriptor.aliases,
    icon: descriptor.icon,
    defaultKeybinding: descriptor.defaultKeybinding,
    keybindings: descriptor.keybindings,
    requiresDrawing: descriptor.requiresDrawing,
  );

  /// Resolves a command for execution.
  ///
  /// Visible commands answer to id, alias and title. Hidden commands answer
  /// only to their exact id, so hiding a group closes its aliases too instead
  /// of leaving a back door in the command line.
  CommandDescriptor? findForExecution(String idOrAlias) {
    final descriptor = registry.find(idOrAlias);
    if (descriptor == null || policy.isVisible(descriptor)) return descriptor;
    final normalized = idOrAlias.trim().toLowerCase();
    return descriptor.id.toLowerCase() == normalized ? descriptor : null;
  }

  /// Parses a command line for execution, rejecting hidden aliases as unknown.
  ///
  /// The verb is compared with the exact id so `query.area` still executes
  /// while `AA` or `Area` does not while the query group is hidden.
  ParsedCommandLine? parseForExecution(String input) {
    final parsed = registry.parseCommandLine(input);
    final descriptor = parsed?.descriptor;
    if (parsed == null || descriptor == null) return parsed;
    if (policy.isVisible(descriptor)) return parsed;
    if (descriptor.id.toLowerCase() == parsed.verb.trim().toLowerCase()) {
      return parsed;
    }
    return ParsedCommandLine(
      raw: parsed.raw,
      descriptor: null,
      args: const {},
      verb: parsed.verb,
    );
  }
}
