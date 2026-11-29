import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../models/settings.dart';
import '../storage/settings.dart';
import 'providers.dart';
import 'shx_fonts.dart';

part 'fonts.g.dart';

/// Font folders the user chose, persisted in `settings.json`.
///
/// Every write also rescans the SHX lookup so an open drawing repaints with the
/// new face immediately; there is no restart and no Save button.
@Riverpod(keepAlive: true)
class FontsNotifier extends _$FontsNotifier {
  FontsStore get _fonts => ref.read(appSettingsProvider).fonts;

  ShxFontsNotifier get _shx => ref.read(shxFontsNotifierProvider.notifier);

  @override
  FontsModel build() => ref.watch(appSettingsProvider).fonts.load();

  /// Adds [path], or the `Fonts` folder inside it when the picker landed on an
  /// install root. Returns the folder that was actually added.
  Future<String> addDirectory(String path) async {
    final resolved = await ShxFontDiscovery.resolveFontDirectory(path);
    final normalized = _absolute(resolved);
    if (normalized.isEmpty) return normalized;
    if (_contains(state.shxDirectories, normalized)) return normalized;
    state = state.copyWith(
      shxDirectories: [...state.shxDirectories, normalized],
    );
    _fonts.save(state);
    await reload();
    return normalized;
  }

  Future<void> removeDirectory(String path) async {
    final normalized = _absolute(path);
    final next = [
      for (final dir in state.shxDirectories)
        if (!_samePath(dir, normalized)) dir,
    ];
    if (next.length == state.shxDirectories.length) return;
    state = state.copyWith(shxDirectories: next);
    _fonts.save(state);
    await reload();
  }

  /// Moves the folder at [index] so it is searched before its neighbours.
  Future<void> moveDirectory(int index, int offset) async {
    final next = [...state.shxDirectories];
    final target = index + offset;
    if (index < 0 || index >= next.length) return;
    if (target < 0 || target >= next.length) return;
    final moved = next.removeAt(index);
    next.insert(target, moved);
    state = state.copyWith(shxDirectories: next);
    _fonts.save(state);
    await reload();
  }

  Future<void> setDetectInstalled({required bool value}) async {
    if (state.detectInstalled == value) return;
    state = state.copyWith(detectInstalled: value);
    _fonts.save(state);
    await reload();
  }

  /// Installed CAD folders that are not configured yet.
  Future<List<String>> detectInstalled() async {
    ShxFontDiscovery.resetSessionCache();
    final found = await ShxFontDiscovery.installed();
    return [
      for (final path in found)
        if (!_contains(state.shxDirectories, path)) path,
    ];
  }

  /// Copies picked `.shx` files into the application support folder.
  ///
  /// Keeping imports inside the support directory means they survive moving or
  /// deleting the folder they came from, and uninstalling is one delete.
  Future<int> importFiles(Iterable<String> paths) async {
    final target = _importedDirectory();
    if (target == null) return 0;
    await target.create(recursive: true);
    var copied = 0;
    for (final raw in paths) {
      final name = p.basename(raw);
      if (!name.toLowerCase().endsWith('.shx')) continue;
      final file = File(raw);
      try {
        if (!file.existsSync()) continue;
        await file.copy(p.join(target.path, name));
        copied += 1;
      } on FileSystemException {
        // One unreadable file must not stop the rest of the selection.
      }
    }
    if (copied > 0) await _shx.reload(force: true);
    return copied;
  }

  /// Removes every copied `.shx`. Settings folders are untouched.
  Future<void> clearImported() async {
    final target = _importedDirectory();
    if (target == null) return;
    try {
      if (target.existsSync()) await target.delete(recursive: true);
    } on FileSystemException {
      return;
    }
    await _shx.reload(force: true);
  }

  Future<void> reload() => _shx.reload(force: true);

  Directory? _importedDirectory() {
    final support = ref.read(settingsProvider).file?.parent.path;
    if (support == null || support.isEmpty) return null;
    return Directory(p.join(support, 'fonts', 'imported'));
  }

  bool _contains(Iterable<String> paths, String path) =>
      paths.any((dir) => _samePath(dir, path));

  static bool _samePath(String a, String b) {
    if (Platform.isWindows || Platform.isMacOS) {
      return a.toLowerCase() == b.toLowerCase();
    }
    return a == b;
  }

  static String _absolute(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    return p.normalize(p.absolute(trimmed));
  }
}
