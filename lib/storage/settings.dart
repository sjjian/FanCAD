import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fancad_ops/fancad_ops.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../models/settings.dart';

/// Persistent application settings.
///
/// Deliberately a single JSON file rather than an embedded database. The whole
/// settings payload is a few kilobytes that is read once at startup and written
/// on a debounce, so a database buys nothing and costs a native dependency on
/// three desktop platforms — which is exactly the kind of fragility that stops
/// a build from working on a contributor's machine.
class SettingsStore extends ChangeNotifier {
  SettingsStore({required this.file, Map<String, Object?>? initial})
    : _values = {...?initial};

  /// An in-memory store, for tests and for the first run before a directory
  /// has been resolved.
  factory SettingsStore.inMemory([Map<String, Object?>? initial]) =>
      SettingsStore(file: null, initial: initial);

  /// Loads settings from `<supportDirectory>/settings.json`.
  ///
  /// A corrupt or unreadable file is treated as absent rather than as a fatal
  /// error: losing preferences is an annoyance, refusing to start is not.
  static Future<SettingsStore> open(String supportDirectory) async {
    final file = File(p.join(supportDirectory, 'settings.json'));
    Map<String, Object?> values = {};
    try {
      if (file.existsSync()) {
        final decoded = jsonDecode(await file.readAsString());
        if (decoded is Map<String, Object?>) values = decoded;
      }
    } on FormatException {
      values = {};
    } on FileSystemException {
      values = {};
    }
    return SettingsStore(file: file, initial: values);
  }

  final File? file;
  final Map<String, Object?> _values;

  Timer? _flush;

  /// How long to coalesce writes for. Long enough that dragging a splitter
  /// produces one write instead of sixty.
  static const Duration flushDelay = Duration(milliseconds: 400);

  Map<String, Object?> get values => Map.unmodifiable(_values);

  bool getBool(String key, {bool fallback = false}) {
    final value = _values[key];
    return value is bool ? value : fallback;
  }

  double getDouble(String key, {double fallback = 0}) {
    final value = _values[key];
    return value is num ? value.toDouble() : fallback;
  }

  int getInt(String key, {int fallback = 0}) {
    final value = _values[key];
    return value is num ? value.toInt() : fallback;
  }

  String getString(String key, {String fallback = ''}) {
    final value = _values[key];
    return value is String ? value : fallback;
  }

  List<String> getStringList(String key) {
    final value = _values[key];
    if (value is! List) return const [];
    return [
      for (final item in value)
        if (item is String && item.trim().isNotEmpty) item.trim(),
    ];
  }

  void set(String key, Object? value) {
    if (_values[key] == value) return;
    if (value == null) {
      _values.remove(key);
    } else {
      _values[key] = value;
    }
    notifyListeners();
    _scheduleFlush();
  }

  /// Adds [entry] to the front of a bounded most-recently-used list.
  ///
  /// A blank or whitespace-only path is ignored: storing it would let a
  /// failed picker hide the drawings the user can actually reopen.
  void pushRecent(String key, String entry, {int limit = 12}) {
    final path = entry.trim();
    if (path.isEmpty) return;
    final existing = getStringList(key).toList()
      ..remove(path)
      ..insert(0, path);
    while (existing.length > limit) {
      existing.removeLast();
    }
    set(key, existing);
  }

  void _scheduleFlush() {
    // An in-memory store has nowhere to write; a timer would only fail tests
    // that change settings and then tear down before the debounce elapses.
    if (file == null) return;
    _flush?.cancel();
    _flush = Timer(flushDelay, () {
      // Fire and forget: a failed settings write must not surface as an
      // unhandled error in the UI isolate.
      flush().catchError((_) {});
    });
  }

  Future<void> flush() async {
    _flush?.cancel();
    _flush = null;
    final target = file;
    if (target == null) return;
    await target.parent.create(recursive: true);
    await target.writeAsString(
      const JsonEncoder.withIndent('  ').convert(_values),
    );
  }

  @override
  void dispose() {
    _flush?.cancel();
    super.dispose();
  }
}

/// Setting keys. Collected in one place so a rename is a single edit rather
/// than a string hunt.
class SettingsKeys {
  const SettingsKeys._();

  static const String themeBrightness = 'appearance.brightness';
  static const String language = 'appearance.language';
  static const String shxActiveDirectory = 'fonts.activeDirectory';
  static const String shxDiscoveredDirectories = 'fonts.discoveredDirectories';
  static const String shxInitialDiscoveryDone = 'fonts.initialDiscoveryDone';
  static const String sidebarWidth = 'layout.sidebarWidth';
  static const String sidebarOpen = 'layout.sidebarOpen';
  static const String sidebarView = 'layout.sidebarView';
  static const String commandPaneHeight = 'layout.commandPaneHeight';
  static const String assistantOpen = 'layout.assistantOpen';
  static const String assistantWidth = 'layout.assistantWidth';
  static const String showGrid = 'viewport.showGrid';
  static const String recentFiles = 'files.recent';
  static const String useImportCache = 'files.useImportCache';
  static const String snapEnabled = 'draft.snapEnabled';
  static const String snapModes = 'draft.snapModes';
  static const String orthoMode = 'draft.ortho';
  static const String polarMode = 'draft.polar';
  static const String polarIncrement = 'draft.polarIncrement';
  static const String aiBaseUrl = 'ai.baseUrl';
  static const String aiModel = 'ai.model';
  static const String aiApiKey = 'ai.apiKey';
  static const String aiApiKeyRef = 'ai.apiKeyEnvVar';
  static const String aiAutoApprove = 'ai.autoApproveEdits';
  static const String aiProfiles = 'ai.profiles';
  static const String aiActiveProfile = 'ai.activeProfile';
  static const String aiChats = 'ai.chats';
  static const String aiActiveChat = 'ai.activeChat';
  static const String mcpEnabled = 'mcp.enabled';
  static const String mcpPort = 'mcp.port';
  static const String mcpToken = 'mcp.token';
  static const String mcpLocal = 'mcp.local';
  static const String mcpAllowlist = 'mcp.allowlist';
  static const String updatesAutoCheck = 'updates.autoCheck';
  static const String updatesPromptedVersion = 'updates.promptedVersion';
  static const String updatesSkippedVersion = 'updates.skippedVersion';
  static const String updatesLastCheckedAt = 'updates.lastCheckedAt';
}

/// Theme and language in `settings.json`.
abstract interface class AppearanceStore {
  AppearanceModel load();

  void save(AppearanceModel value);
}

class AppearanceSettings implements AppearanceStore {
  AppearanceSettings(this._store);

  final SettingsStore _store;

  @override
  AppearanceModel load() {
    return AppearanceModel(
      theme: ThemePreference.parse(
        _store.getString(SettingsKeys.themeBrightness, fallback: 'dark'),
      ),
      language: FanCadLanguage.parse(
        _store.getString(
          SettingsKeys.language,
          fallback: FanCadLanguage.english,
        ),
      ),
    );
  }

  @override
  void save(AppearanceModel value) {
    _store.set(SettingsKeys.themeBrightness, value.theme.id);
    _store.set(SettingsKeys.language, value.language);
  }
}

/// SHX font folders in `settings.json`.
abstract interface class FontsStore {
  FontsModel load();

  void save(FontsModel value);
}

class FontsSettings implements FontsStore {
  FontsSettings(this._store);

  final SettingsStore _store;

  @override
  FontsModel load() {
    final active = _store.getString(SettingsKeys.shxActiveDirectory).trim();
    return FontsModel(
      activeDirectory: active.isEmpty ? null : active,
      discoveredDirectories: _store.getStringList(
        SettingsKeys.shxDiscoveredDirectories,
      ),
      initialDiscoveryDone: _store.getBool(
        SettingsKeys.shxInitialDiscoveryDone,
      ),
    );
  }

  @override
  void save(FontsModel value) {
    _store.set(SettingsKeys.shxActiveDirectory, value.activeDirectory);
    _store.set(
      SettingsKeys.shxDiscoveredDirectories,
      value.discoveredDirectories,
    );
    _store.set(
      SettingsKeys.shxInitialDiscoveryDone,
      value.initialDiscoveryDone,
    );
  }
}

/// Whether this process listens for an MCP stdio proxy.
///
/// The HTTP URL Cursor copies from settings uses the port and token on
/// [McpModel].
abstract interface class McpStore {
  McpModel load();

  void save(McpModel value);
}

class McpSettings implements McpStore {
  McpSettings(this._store);

  final SettingsStore _store;

  @override
  McpModel load() {
    return McpModel(
      bind: McpBindModel(
        enabled: _store.getBool(SettingsKeys.mcpEnabled, fallback: true),
        port: _store.getInt(SettingsKeys.mcpPort, fallback: defaultMcpPort),
        local: _store.getBool(SettingsKeys.mcpLocal, fallback: true),
        allowlist: _allowlist(),
      ),
      token: _ensureToken(),
    );
  }

  @override
  void save(McpModel value) {
    _store.set(SettingsKeys.mcpEnabled, value.bind.enabled);
    _store.set(SettingsKeys.mcpPort, value.bind.port);
    _store.set(SettingsKeys.mcpLocal, value.bind.local);
    _store.set(SettingsKeys.mcpAllowlist, value.bind.allowlist);
    _store.set(SettingsKeys.mcpToken, value.token);
  }

  List<String> _allowlist() {
    final raw = _store.values[SettingsKeys.mcpAllowlist];
    if (raw is String) return parseMcpAllowlist(raw);
    return parseMcpAllowlist(
      _store.getStringList(SettingsKeys.mcpAllowlist).join(','),
    );
  }

  String _ensureToken() {
    final existing = _store.getString(SettingsKeys.mcpToken);
    if (existing.isNotEmpty) return existing;
    final next = randomMcpToken();
    _store.set(SettingsKeys.mcpToken, next);
    return next;
  }
}

/// Update preferences in `settings.json`.
abstract interface class UpdatesStore {
  UpdatesModel load();

  void save(UpdatesModel value);
}

class UpdatesSettings implements UpdatesStore {
  UpdatesSettings(this._store);

  final SettingsStore _store;

  @override
  UpdatesModel load() {
    return UpdatesModel(
      autoCheck: _store.getBool(SettingsKeys.updatesAutoCheck, fallback: true),
      promptedVersion: _store.getString(SettingsKeys.updatesPromptedVersion),
      skippedVersion: _store.getString(SettingsKeys.updatesSkippedVersion),
      lastCheckedAt: DateTime.tryParse(
        _store.getString(SettingsKeys.updatesLastCheckedAt),
      ),
    );
  }

  @override
  void save(UpdatesModel value) {
    _store.set(SettingsKeys.updatesAutoCheck, value.autoCheck);
    _store.set(SettingsKeys.updatesPromptedVersion, value.promptedVersion);
    _store.set(SettingsKeys.updatesSkippedVersion, value.skippedVersion);
    _store.set(
      SettingsKeys.updatesLastCheckedAt,
      value.lastCheckedAt?.toIso8601String(),
    );
  }
}
