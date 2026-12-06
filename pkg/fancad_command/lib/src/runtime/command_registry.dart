import 'dart:async';

import 'package:fancad_core/fancad_core.dart';

import 'command_definition.dart';
import 'command_context.dart';
import 'command_result.dart';
import 'disposable.dart';

/// Decorates a finished command result with host policy.
typedef CommandResultDecorator =
    CommandResult Function(CommandResult result, CommandContext context);

/// Raised when a command id is registered twice.
class DuplicateCommandException implements Exception {
  const DuplicateCommandException(this.id, this.owner, {this.alias});

  final String id;
  final String owner;

  /// The alias that collided, or null when the command id itself did.
  final String? alias;

  @override
  String toString() {
    final by = owner.isEmpty ? '' : ' by $owner';
    final alias = this.alias;
    if (alias != null) {
      return 'Alias "$alias" for "$id" is already registered$by';
    }
    return 'Command "$id" is already registered$by';
  }
}

/// The single source of truth for every action the application can perform.
///
/// Built-in features, plugin contributions and AI tools all live here. There is
/// no second path: if something is not in this registry, it cannot be invoked
/// from the palette, the command line, a keybinding, a plugin or the model.
class CommandRegistry {
  CommandRegistry({this.decorateResult});

  /// Optional host policy applied after a command finishes.
  ///
  /// The registry itself stays domain-neutral; a host can annotate a result
  /// with its own policy, for example how a partial edit is reported.
  final CommandResultDecorator? decorateResult;

  final Map<String, CommandDefinition> _commands = {};

  /// Alias and title lookup, lower-cased.
  final Map<String, String> _aliases = {};

  final StreamController<CommandRegistry> _changes =
      StreamController<CommandRegistry>.broadcast(sync: true);

  /// Fires whenever commands are added or removed, so palettes can refresh.
  Stream<CommandRegistry> get changes => _changes.stream;

  Iterable<CommandDefinition> get all => _commands.values;

  /// Registers [descriptor]. Disposing the result unregisters it.
  Disposable register(CommandDefinition descriptor) {
    final existing = _commands[descriptor.id];
    if (existing != null) {
      throw DuplicateCommandException(descriptor.id, existing.extensionId);
    }
    for (final alias in descriptor.aliases) {
      final normalized = alias.toLowerCase();
      final aliasOwner = _aliases[normalized];
      if (aliasOwner != null && aliasOwner != descriptor.id) {
        throw DuplicateCommandException(
          descriptor.id,
          _commands[aliasOwner]?.extensionId ?? '',
          alias: alias,
        );
      }
      final idOwner = _commands[normalized];
      if (idOwner != null && idOwner.id != descriptor.id) {
        throw DuplicateCommandException(
          descriptor.id,
          idOwner.extensionId,
          alias: alias,
        );
      }
    }
    _commands[descriptor.id] = descriptor;
    for (final alias in descriptor.aliases) {
      _aliases[alias.toLowerCase()] = descriptor.id;
    }
    _notify();
    return Disposable.callback(() => _unregister(descriptor));
  }

  /// Registers many commands, returning one disposable for the whole batch.
  Disposable registerAll(Iterable<CommandDefinition> descriptors) {
    final bag = DisposableBag();
    for (final descriptor in descriptors) {
      bag.add(register(descriptor));
    }
    return bag;
  }

  void _unregister(CommandDefinition descriptor) {
    if (_commands[descriptor.id] != descriptor) return;
    _commands.remove(descriptor.id);
    _aliases.removeWhere((_, id) => id == descriptor.id);
    _notify();
  }

  CommandDefinition? find(String idOrAlias) {
    final direct = _commands[idOrAlias];
    if (direct != null) return direct;
    final normalized = idOrAlias.trim().toLowerCase();
    final aliased = _aliases[normalized];
    if (aliased != null) return _commands[aliased];
    // Fall back to a case-insensitive id match, so `DRAW.LINE` typed at the
    // command line resolves the same as `draw.line`.
    for (final descriptor in _commands.values) {
      if (descriptor.id.toLowerCase() == normalized) return descriptor;
    }
    // Then to a title match, which is how AutoCAD verbs like `LINE` work.
    for (final descriptor in _commands.values) {
      if (descriptor.title.toLowerCase() == normalized) return descriptor;
    }
    return null;
  }

  bool contains(String id) => _commands.containsKey(id);

  /// Fuzzy search for the command palette. Ranks exact prefix matches on the
  /// title first, then id matches, then subsequence matches.
  List<CommandDefinition> search(String query, {int limit = 50}) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) {
      final sorted = _commands.values.toList()
        ..sort((a, b) => a.title.compareTo(b.title));
      return sorted.take(limit).toList();
    }
    final scored = <(int, CommandDefinition)>[];
    for (final descriptor in _commands.values) {
      final score = _score(descriptor, normalized);
      if (score > 0) scored.add((score, descriptor));
    }
    scored.sort((a, b) {
      final byScore = b.$1.compareTo(a.$1);
      return byScore != 0 ? byScore : a.$2.title.compareTo(b.$2.title);
    });
    return [for (final entry in scored.take(limit)) entry.$2];
  }

  static int _score(CommandDefinition descriptor, String query) {
    final title = descriptor.title.toLowerCase();
    final id = descriptor.id.toLowerCase();
    if (title == query || id == query) return 1000;
    for (final alias in descriptor.aliases) {
      if (alias.toLowerCase() == query) return 900;
    }
    if (title.startsWith(query)) return 800;
    if (id.startsWith(query)) return 700;
    if (title.contains(query)) return 600;
    if (id.contains(query)) return 500;
    if (descriptor.category.toLowerCase().contains(query)) return 300;
    if (_isSubsequence(query, title)) return 200;
    if (_isSubsequence(query, id)) return 150;
    return 0;
  }

  static bool _isSubsequence(String needle, String haystack) {
    var index = 0;
    for (var i = 0; i < haystack.length && index < needle.length; i++) {
      if (haystack[i] == needle[index]) index++;
    }
    return index == needle.length;
  }

  /// Executes a command by id.
  ///
  /// [contextBuilder] is supplied by the host, which owns the session and the
  /// input implementation. The registry only sequences the call.
  Future<CommandResult> run(
    String idOrAlias, {
    required CommandContext Function(CommandDefinition descriptor)
    contextBuilder,
    Map<String, Object?> args = const {},
    ChangeSource source = ChangeSource.user,
  }) async {
    final descriptor = find(idOrAlias);
    if (descriptor == null) {
      return CommandResult.failed('Unknown command: $idOrAlias');
    }

    CommandResult result;
    CommandContext? context;
    try {
      context = contextBuilder(descriptor);
      final produced = await descriptor.run(context);
      result = produced;
    } on CommandCancelled catch (cancelled) {
      result = CommandResult.cancelled(cancelled.reason);
    } catch (error, stack) {
      // A misbehaving command, especially one from a plugin, must not take the
      // application down with it.
      result = CommandResult.failed('$error');
      assert(() {
        // ignore: avoid_print
        print('Command ${descriptor.id} failed: $error\n$stack');
        return true;
      }());
    }
    if (context != null) {
      final decorate = decorateResult;
      if (decorate != null) result = decorate(result, context);
    }
    return result;
  }

  /// Parses a command-line entry into a command and positional arguments.
  ///
  /// Accepts `line 0,0 10,10` as well as `draw.line start=0,0 end=10,10`.
  /// Positional values are bound to the declared parameters in order, which is
  /// what makes typed input feel like a real CAD command line.
  ParsedCommandLine? parseCommandLine(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return null;
    final tokens = _tokenize(trimmed);
    if (tokens.isEmpty) return null;
    final descriptor = find(tokens.first);
    if (descriptor == null) {
      return ParsedCommandLine(
        raw: trimmed,
        definition: null,
        args: const {},
        verb: tokens.first,
      );
    }
    final args = <String, Object?>{};
    final positional = <String>[];
    for (final token in tokens.skip(1)) {
      final separator = token.indexOf('=');
      if (separator > 0) {
        final key = token.substring(0, separator);
        final value = token.substring(separator + 1);
        args[key] = value;
      } else {
        positional.add(token);
      }
    }
    var index = 0;
    for (final input in descriptor.inputs) {
      if (index >= positional.length) break;
      if (args.containsKey(input.name)) continue;
      args[input.name] = positional[index++];
    }
    return ParsedCommandLine(
      raw: trimmed,
      definition: descriptor,
      args: args,
      verb: tokens.first,
      extra: positional.skip(index).toList(),
    );
  }

  static List<String> _tokenize(String input) {
    final tokens = <String>[];
    final buffer = StringBuffer();
    var inQuotes = false;
    for (var i = 0; i < input.length; i++) {
      final char = input[i];
      if (char == '"') {
        inQuotes = !inQuotes;
        continue;
      }
      if (!inQuotes && (char == ' ' || char == '\t')) {
        if (buffer.isNotEmpty) {
          tokens.add(buffer.toString());
          buffer.clear();
        }
        continue;
      }
      buffer.write(char);
    }
    if (buffer.isNotEmpty) tokens.add(buffer.toString());
    return tokens;
  }

  void _notify() {
    if (!_changes.isClosed) _changes.add(this);
  }

  void dispose() {
    _changes.close();
  }
}

/// The result of parsing a command-line entry.
class ParsedCommandLine {
  const ParsedCommandLine({
    required this.raw,
    required this.definition,
    required this.args,
    required this.verb,
    this.extra = const [],
  });

  final String raw;
  final CommandDefinition? definition;
  final Map<String, Object?> args;

  /// The verb the user actually typed, which may be an alias.
  final String verb;

  /// Tokens left over after binding declared parameters.
  final List<String> extra;

  bool get isResolved => definition != null;
}
