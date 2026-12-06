import 'dart:async';

import 'command.dart';

/// Something that can be torn down.
abstract class Disposable {
  void dispose();

  factory Disposable.callback(void Function() onDispose) =>
      _CallbackDisposable(onDispose);

  static const Disposable noop = _NoopDisposable();
}

class _CallbackDisposable implements Disposable {
  _CallbackDisposable(this._onDispose);

  final void Function() _onDispose;
  bool _disposed = false;

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _onDispose();
  }
}

class _NoopDisposable implements Disposable {
  const _NoopDisposable();

  @override
  void dispose() {}
}

/// Owns a set of disposables and tears them down together.
class DisposableBag implements Disposable {
  DisposableBag({this.debugLabel = ''});

  final String debugLabel;
  final List<Disposable> _children = [];
  bool _disposed = false;

  bool get isDisposed => _disposed;
  int get length => _children.length;

  T add<T extends Disposable>(T child) {
    if (_disposed) {
      child.dispose();
      return child;
    }
    _children.add(child);
    return child;
  }

  void addCallback(void Function() onDispose) =>
      add(Disposable.callback(onDispose));

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (var i = _children.length - 1; i >= 0; i--) {
      _children[i].dispose();
    }
    _children.clear();
  }
}

/// Raised when a command id or alias is registered twice.
class DuplicateCommandException implements Exception {
  const DuplicateCommandException(this.id, this.owner, {this.alias});

  final String id;
  final String owner;
  final String? alias;

  @override
  String toString() {
    final by = owner.isEmpty ? '' : ' by $owner';
    if (alias != null) {
      return 'Alias "$alias" for "$id" is already registered$by';
    }
    return 'Command "$id" is already registered$by';
  }
}

/// The commands the application can execute.
class CommandRegistry {
  CommandRegistry();

  final Map<String, CommandDefinition> _commands = {};
  final Map<String, String> _aliases = {};

  final StreamController<CommandRegistry> _changes =
      StreamController<CommandRegistry>.broadcast(sync: true);

  Stream<CommandRegistry> get changes => _changes.stream;

  Iterable<CommandDefinition> get all => _commands.values;

  /// Registers [command]. Disposing the result unregisters it.
  Disposable register(CommandDefinition command) {
    final existing = _commands[command.id];
    if (existing != null) {
      throw DuplicateCommandException(command.id, existing.extensionId);
    }
    for (final alias in command.aliases) {
      final normalized = alias.toLowerCase();
      final aliasOwner = _aliases[normalized];
      if (aliasOwner != null && aliasOwner != command.id) {
        throw DuplicateCommandException(
          command.id,
          _commands[aliasOwner]?.extensionId ?? '',
          alias: alias,
        );
      }
      final idOwner = _commands[normalized];
      if (idOwner != null && idOwner.id != command.id) {
        throw DuplicateCommandException(
          command.id,
          idOwner.extensionId,
          alias: alias,
        );
      }
    }
    _commands[command.id] = command;
    for (final alias in command.aliases) {
      _aliases[alias.toLowerCase()] = command.id;
    }
    _notify();
    return Disposable.callback(() => _unregister(command));
  }

  Disposable registerAll(Iterable<CommandDefinition> commands) {
    final bag = DisposableBag();
    for (final command in commands) {
      bag.add(register(command));
    }
    return bag;
  }

  void _unregister(CommandDefinition command) {
    if (_commands[command.id] != command) return;
    _commands.remove(command.id);
    _aliases.removeWhere((_, id) => id == command.id);
    _notify();
  }

  CommandDefinition? find(String idOrAlias) {
    final direct = _commands[idOrAlias];
    if (direct != null) return direct;
    final normalized = idOrAlias.trim().toLowerCase();
    final aliased = _aliases[normalized];
    if (aliased != null) return _commands[aliased];
    for (final command in _commands.values) {
      if (command.id.toLowerCase() == normalized) return command;
    }
    for (final command in _commands.values) {
      if (command.title.toLowerCase() == normalized) return command;
    }
    return null;
  }

  bool contains(String id) => _commands.containsKey(id);

  /// Fuzzy search used by the palette. This is a lookup helper, not flow.
  List<CommandDefinition> search(String query, {int limit = 50}) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) {
      final sorted = _commands.values.toList()
        ..sort((a, b) => a.title.compareTo(b.title));
      return sorted.take(limit).toList();
    }
    final scored = <(int, CommandDefinition)>[];
    for (final command in _commands.values) {
      final score = _score(command, normalized);
      if (score > 0) scored.add((score, command));
    }
    scored.sort((a, b) {
      final byScore = b.$1.compareTo(a.$1);
      return byScore != 0 ? byScore : a.$2.title.compareTo(b.$2.title);
    });
    return [for (final entry in scored.take(limit)) entry.$2];
  }

  static int _score(CommandDefinition command, String query) {
    final title = command.title.toLowerCase();
    final id = command.id.toLowerCase();
    if (title == query || id == query) return 1000;
    for (final alias in command.aliases) {
      if (alias.toLowerCase() == query) return 900;
    }
    if (title.startsWith(query)) return 800;
    if (id.startsWith(query)) return 700;
    if (title.contains(query)) return 600;
    if (id.contains(query)) return 500;
    if (command.category.toLowerCase().contains(query)) return 300;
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

  void _notify() {
    if (!_changes.isClosed) _changes.add(this);
  }

  void dispose() {
    _changes.close();
  }
}
