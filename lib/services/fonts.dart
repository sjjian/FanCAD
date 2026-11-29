import 'dart:async';
import 'dart:io';

import 'package:fancad_core/fancad_core.dart';
import 'package:path/path.dart' as p;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../models/fonts.dart';
import '../models/settings.dart';
import '../storage/settings.dart';
import 'font_paths.dart';
import 'providers.dart';
import 'shx_fonts.dart';

part 'fonts.g.dart';

/// SHX font folders and the FanCAD font library they feed.
///
/// The renderer only reads `<support>/fonts` (the library).
/// [FontsModel.activeDirectory] is copied into it; the folder is a reference,
/// the library is the working copy. Rebuilding deletes the library, copies the
/// `.shx` files of the active folder, then rescans.
@Riverpod(keepAlive: true)
class FontsNotifier extends _$FontsNotifier {
  FontsStore get _fonts => ref.read(appSettingsProvider).fonts;

  ShxFontsNotifier get _shx => ref.read(shxFontsNotifierProvider.notifier);

  Future<int>? _syncInFlight;
  bool _syncAgain = false;
  Future<void>? _initialDiscoveryInFlight;
  late Future<void> _ready;
  bool _disposed = false;

  @override
  FontsModel build() {
    // Read once: this notifier is the only writer of the font sources, and
    // rebuilding it on its own save would leave two sync loops racing.
    ref.onDispose(() => _disposed = true);
    final stored = ref.read(appSettingsProvider).fonts.load();
    // A hand-edited relative or blank path is canonicalized in memory; the
    // next real change persists it.
    final active = fontAbsolutePath(stored.activeDirectory ?? '');
    final model = active == (stored.activeDirectory ?? '')
        ? stored
        : stored.copyWith(activeDirectory: active.isEmpty ? null : active);
    _ready = Future.microtask(_prepare);
    return model;
  }

  /// Completes once the first launch work — silent discovery and the library
  /// rebuild it may need — is done.
  ///
  /// A canvas that reports missing fonts before this is done would report
  /// faces the rebuild is about to copy, so it waits instead.
  Future<void> get ready => _ready;

  /// Adds [path], or the `Fonts` folder inside it when the picker landed on an
  /// install root, to the known folders without changing the active source.
  Future<String?> addDirectory(String path) async {
    final resolved = await ShxFontDiscovery.resolveFontDirectory(path);
    final normalized = fontAbsolutePath(resolved);
    if (normalized.isEmpty) return null;
    if (_isLibraryPath(normalized)) return null;
    if (!_contains(state.discoveredDirectories, normalized)) {
      state = state.copyWith(
        discoveredDirectories: [...state.discoveredDirectories, normalized],
      );
      _fonts.save(state);
    }
    await _refreshCounts();
    return normalized;
  }

  /// Selects [path] as the active font folder and syncs the library.
  Future<void> useDirectory(String path) async {
    final resolved = await ShxFontDiscovery.resolveFontDirectory(path);
    final normalized = fontAbsolutePath(resolved);
    if (normalized.isEmpty) return;
    if (_isLibraryPath(normalized)) return;
    final discovered = [
      ...state.discoveredDirectories,
      if (!_contains(state.discoveredDirectories, normalized)) normalized,
    ];
    state = state.copyWith(
      activeDirectory: normalized,
      discoveredDirectories: discovered,
    );
    _fonts.save(state);
    await sync();
  }

  /// Resolves and appends every folder in [paths] that is not in the known
  /// folder list yet, without changing the active source.
  Future<int> addDiscoveredDirectories(Iterable<String> paths) async {
    final next = [...state.discoveredDirectories];
    var added = 0;
    for (final raw in paths) {
      final resolved = await ShxFontDiscovery.resolveFontDirectory(raw);
      final normalized = fontAbsolutePath(resolved);
      if (normalized.isEmpty) continue;
      if (_isLibraryPath(normalized)) continue;
      if (_contains(next, normalized)) continue;
      next.add(normalized);
      added++;
    }
    if (added == 0 && state.initialDiscoveryDone) {
      await _refreshCounts();
      return 0;
    }
    state = state.copyWith(
      discoveredDirectories: next,
      initialDiscoveryDone: true,
    );
    _fonts.save(state);
    await _refreshCounts();
    return added;
  }

  /// Clears the active folder and empties the FanCAD font library.
  ///
  /// The escape hatch for a broken font setup. Discovered folders stay in the
  /// list, so the user can pick one again without a new disk walk; only the
  /// selection and the copied faces go away, and the canvas falls back to
  /// system fonts.
  Future<void> reset() async {
    // Clear the selection first: a sync that starts after this point sees no
    // folder and copies nothing.
    state = state.copyWith(activeDirectory: null);
    _fonts.save(state);
    // A copy already in flight captures the old folder before its first
    // `await`, so let it finish before the library is deleted. Dart is
    // single-threaded, but `await` points in a per-file copy are exactly where
    // this method can interleave with it.
    try {
      await _syncInFlight;
    } catch (_) {
      // A failed copy is already reported by the caller that asked for it.
    }
    final target = _libraryDirectory();
    if (target != null) {
      try {
        if (target.existsSync()) await target.delete(recursive: true);
      } on FileSystemException {
        // A locked file must not keep the settings pointing at nothing.
      }
    }
    await _refreshCounts();
    if (_disposed) return;
    await _shx.reload(force: true);
  }

  /// Installed CAD folders that are not in the known folder list yet.
  Future<List<String>> discoverCandidates({bool refresh = false}) async {
    final found = await ref.read(shxFontScanProbeProvider)(refresh: refresh);
    return [
      for (final path in found)
        if (!_contains(state.discoveredDirectories, path) &&
            !_isLibraryPath(path))
          path,
    ];
  }

  /// Finds discovered folders that are not currently active and contain at
  /// least one of the [missingFamilies].
  Future<List<ShxFontCandidateMatchModel>> matchDiscoveredForMissing(
    Iterable<String> missingFamilies,
  ) async {
    final wanted = <String, String>{};
    for (final raw in missingFamilies) {
      final key = ShxFontTable.normalizeFamily(raw);
      if (key.isNotEmpty) wanted.putIfAbsent(key, () => raw);
    }
    if (wanted.isEmpty) return const [];

    if (!state.initialDiscoveryDone) {
      await _discoverOnceSilently();
    }
    final candidates = [
      for (final dir in state.discoveredDirectories)
        if (!_contains([?state.activeDirectory], dir) && !_isLibraryPath(dir))
          dir,
    ];
    if (candidates.isEmpty) return const [];

    final matches = <ShxFontCandidateMatchModel>[];
    for (final dir in candidates) {
      final folder = Directory(dir);
      if (!folder.existsSync()) continue;
      final available = <String>{};
      var count = 0;
      try {
        await for (final entity in folder.list(followLinks: true)) {
          if (entity is! File) continue;
          final name = p.basename(entity.path);
          if (!name.toLowerCase().endsWith('.shx')) continue;
          count += 1;
          if (count > ShxFontCatalog.maxFilesPerDirectory) break;
          final family = ShxFontTable.normalizeFamily(name);
          if (wanted.containsKey(family)) {
            available.add(family);
          }
        }
      } on FileSystemException {
        continue;
      }
      if (available.isNotEmpty) {
        matches.add(
          ShxFontCandidateMatchModel(
            path: dir,
            matchedFonts: [
              for (final entry in wanted.entries)
                if (available.contains(entry.key)) entry.value,
            ],
          ),
        );
      }
    }
    matches.sort(
      (a, b) => b.matchedFonts.length.compareTo(a.matchedFonts.length),
    );
    return matches;
  }

  /// Rebuilds the FanCAD font library from the active folder.
  ///
  /// The active folder can change while a copy is running (the user picks
  /// another row), so a call during a sync sets a dirty flag and the running
  /// loop repeats with the latest selection.
  Future<int> sync() {
    if (_disposed) return Future.value(0);
    final running = _syncInFlight;
    if (running != null) {
      _syncAgain = true;
      return running;
    }
    final future = _runSync();
    _syncInFlight = future;
    return future.whenComplete(() => _syncInFlight = null);
  }

  Future<int> _runSync() async {
    var copied = 0;
    do {
      _syncAgain = false;
      copied = await _syncOnce();
    } while (_syncAgain);
    if (!_disposed && _libraryDirectory() != null) {
      await _shx.reload(force: true);
    }
    return copied;
  }

  Future<int> _syncOnce() async {
    final source = state.activeDirectory;
    final target = _libraryDirectory();
    if (target != null) {
      try {
        if (target.existsSync()) await target.delete(recursive: true);
        await target.create(recursive: true);
      } on FileSystemException {
        // The library is a cache; a failed rebuild leaves an empty table.
      }
    }

    final counts = <String, int>{};
    var copied = 0;
    if (source != null && !_isLibraryPath(source)) {
      final folder = Directory(source);
      var count = 0;
      if (folder.existsSync()) {
        try {
          await for (final entity in folder.list(followLinks: true)) {
            if (entity is! File) continue;
            final name = p.basename(entity.path);
            if (!name.toLowerCase().endsWith('.shx')) continue;
            count += 1;
            if (count > ShxFontCatalog.maxFilesPerDirectory) break;
            if (target == null) continue;
            try {
              await entity.copy(p.join(target.path, name));
              copied += 1;
            } on FileSystemException {
              // One unreadable face must not stop the rest of the library.
            }
          }
        } on FileSystemException {
          // A vanished or unreadable source contributes nothing.
        }
      }
      counts[source] = count;
    }
    if (_disposed) return copied;
    for (final dir in state.discoveredDirectories) {
      if (!counts.containsKey(dir)) {
        counts[dir] = await _countShx(dir);
      }
    }
    if (_disposed) return copied;
    ref.read(fontSourceCountsProvider.notifier).setAll(counts);
    return copied;
  }

  /// Counts the `.shx` files in every known folder without touching the library.
  Future<void> _refreshCounts() async {
    final counts = <String, int>{};
    final active = state.activeDirectory;
    if (active != null) counts[active] = await _countShx(active);
    for (final dir in state.discoveredDirectories) {
      if (_disposed) return;
      if (counts.containsKey(dir)) continue;
      counts[dir] = await _countShx(dir);
    }
    if (_disposed) return;
    ref.read(fontSourceCountsProvider.notifier).setAll(counts);
  }

  Future<void> _prepare() async {
    if (_disposed) return;
    if (!state.initialDiscoveryDone) {
      await _discoverOnceSilently();
    }
    if (_disposed) return;
    // Only a rebuild needs the library; the per-folder counts are for the
    // settings page, which asks for them when it opens.
    await _syncIfNeeded();
  }

  /// Counts the `.shx` files of every known folder.
  ///
  /// Called by the settings page when it opens, and by [addDirectory] and
  /// [addDiscoveredDirectories] after the list grows.
  Future<void> refreshCounts() => _refreshCounts();

  Future<void> _discoverOnceSilently() {
    if (_disposed || state.initialDiscoveryDone) return Future.value();
    if (ref.read(settingsProvider).file == null) return Future.value();
    final running = _initialDiscoveryInFlight;
    if (running != null) return running;
    final future = _runSilentDiscovery();
    _initialDiscoveryInFlight = future;
    return future.whenComplete(() => _initialDiscoveryInFlight = null);
  }

  Future<void> _runSilentDiscovery() async {
    final found = await ref.read(shxFontScanProbeProvider)();
    if (_disposed) return;
    final next = [...state.discoveredDirectories];
    for (final raw in found) {
      final normalized = fontAbsolutePath(raw);
      if (normalized.isEmpty) continue;
      if (_isLibraryPath(normalized)) continue;
      if (_contains(next, normalized)) continue;
      next.add(normalized);
    }
    state = state.copyWith(
      discoveredDirectories: next,
      initialDiscoveryDone: true,
    );
    _fonts.save(state);
  }

  /// First run after an upgrade, or a missing/empty library, needs a rebuild.
  /// An empty active folder clears a stale library left by older settings.
  Future<bool> _syncIfNeeded() async {
    if (_disposed) return false;
    final target = _libraryDirectory();
    if (target == null) return false;
    await _removeLegacyImported(target);
    final exists = target.existsSync();
    if (state.activeDirectory == null) {
      if (exists && await _countShx(target.path) > 0) {
        await sync();
        return true;
      }
      return false;
    }
    if (!exists) {
      await sync();
      return true;
    }
    if (await _countShx(target.path) == 0) {
      await sync();
      return true;
    }
    return false;
  }

  /// The old per-file import folder is superseded by the library copy.
  Future<void> _removeLegacyImported(Directory library) async {
    final legacy = Directory(p.join(library.path, 'imported'));
    if (!legacy.existsSync()) return;
    try {
      await legacy.delete(recursive: true);
    } on FileSystemException {
      // A locked legacy folder is harmless; the library copy is authoritative.
    }
  }

  Directory? _libraryDirectory() {
    final support = ref.read(settingsProvider).file?.parent.path;
    if (support == null || support.isEmpty) return null;
    return Directory(p.join(support, 'fonts'));
  }

  bool _isLibraryPath(String path) {
    final target = _libraryDirectory();
    if (target == null) return false;
    var library = p.normalize(target.path);
    var normalized = p.normalize(path);
    if (Platform.isWindows || Platform.isMacOS) {
      library = library.toLowerCase();
      normalized = normalized.toLowerCase();
    }
    return library == normalized || p.isWithin(library, normalized);
  }

  static Future<int> _countShx(String path) async {
    final folder = Directory(path);
    if (!folder.existsSync()) return 0;
    var count = 0;
    try {
      await for (final entity in folder.list(followLinks: true)) {
        if (entity is File &&
            p.basename(entity.path).toLowerCase().endsWith('.shx')) {
          count += 1;
          if (count >= ShxFontCatalog.maxFilesPerDirectory) break;
        }
      }
    } on FileSystemException {
      return count;
    }
    return count;
  }

  bool _contains(Iterable<String> paths, String path) =>
      paths.any((dir) => sameFontPath(dir, path));

}

/// Runtime `.shx` count for each known font folder.
///
/// Kept out of [FontsModel] because it is disk state, not a preference.
@Riverpod(keepAlive: true)
class FontSourceCounts extends _$FontSourceCounts {
  @override
  ShxFontCountsModel build() => const ShxFontCountsModel();

  void setAll(Map<String, int> counts) =>
      state = ShxFontCountsModel(counts: counts);
}
