import 'dart:async';
import 'dart:io';

import 'package:fancad_core/fancad_core.dart';
import 'package:path/path.dart' as p;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../models/fonts.dart';
import '../models/settings.dart';
import 'providers.dart';

part 'shx_fonts.g.dart';

/// Extra folders to search, separated by `;` on Windows and `:` elsewhere.
const String shxFontsEnvPath = 'FANCAD_FONT_PATH';

/// Platforms the discovery code knows about.
///
/// Passing one explicitly keeps the Windows and Linux layouts testable on a
/// macOS checkout.
enum ShxPlatform { windows, macos, linux }

/// One scan of the ordered search path.
class ShxFontScan {
  const ShxFontScan({
    required this.directories,
    required this.table,
    required this.families,
    required this.warnings,
  });

  final List<ShxFontDirectoryModel> directories;
  final ShxFontTable table;
  final List<String> families;

  /// Warnings raised by this scan, including the ones a lazy face raises when
  /// it is read by `preload`. Kept per scan so a warning from the previous
  /// drawing does not resurface in the settings page.
  final Set<String> warnings;

  int get loadedFamilies => families.length;
}

/// Builds a lazy SHX table from a list of folders.
///
/// Scanning only reads directory entries. A face is parsed the first time a
/// drawing asks for it, so a folder with hundreds of SHX files cannot stall an
/// open, and a face that is never used costs nothing.
class ShxFontCatalog {
  ShxFontCatalog({Map<String, String>? environment})
    : environment = environment ?? Platform.environment;

  /// Largest file the parser will read. A CAD big font is a few megabytes;
  /// anything past this is a wrong file, not a font.
  static const int maxFontBytes = 32 * 1024 * 1024;

  /// Entries considered in one folder. Keeps a picked drive root bounded.
  static const int maxFilesPerDirectory = 20000;

  /// Parsed faces kept between reloads. The table itself memoizes per scan.
  ///
  /// A CAD install ships about 80 faces, and a sheet set can use most of them;
  /// a smaller cap made the catalog re-read and re-parse a face it had just
  /// dropped.
  static const int maxParsedFonts = 96;

  final Map<String, String> environment;
  final Map<String, _CachedShxFont> _cache = {};

  /// Indexes every folder in [roots], first folder winning a family.
  Future<ShxFontScan> scan(List<ShxFontDirectoryModel> roots) async {
    final warnings = <String>{};
    final byFamily = <String, String>{};
    final directories = <ShxFontDirectoryModel>[];
    for (final root in roots) {
      final folder = Directory(root.path);
      final exists = folder.existsSync();
      if (!exists) {
        directories.add(
          root.copyWith(status: ShxDirectoryStatus.missing, fontCount: 0),
        );
        continue;
      }
      var count = 0;
      var unreadable = false;
      try {
        await for (final entity in folder.list(followLinks: true)) {
          if (entity is! File) continue;
          final name = p.basename(entity.path);
          if (!name.toLowerCase().endsWith('.shx')) continue;
          count += 1;
          if (count > maxFilesPerDirectory) {
            warnings.add(
              '${root.path}: only the first $maxFilesPerDirectory entries were read.',
            );
            break;
          }
          final family = ShxFontTable.normalizeFamily(name);
          if (family.isEmpty) continue;
          // First folder wins: the search path is the priority list.
          byFamily.putIfAbsent(family, () => entity.path);
        }
      } on FileSystemException {
        unreadable = true;
      }
      directories.add(
        root.copyWith(
          status: unreadable
              ? ShxDirectoryStatus.unreadable
              : count == 0
              ? ShxDirectoryStatus.empty
              : ShxDirectoryStatus.ready,
          fontCount: count,
        ),
      );
    }

    final loaders = <String, ShxFont? Function()>{};
    byFamily.forEach((family, path) {
      loaders[family] = () => _fontAt(path, warnings);
    });
    final families = byFamily.keys.toList()..sort();
    return ShxFontScan(
      directories: directories,
      table: ShxFontTable.lazy(loaders),
      families: families,
      warnings: warnings,
    );
  }

  /// Drops a parsed face whose file changed since it was read.
  ShxFont? _fontAt(String path, Set<String> warnings) {
    FileStat? stat;
    try {
      stat = File(path).statSync();
    } on FileSystemException {
      stat = null;
    }
    final cached = _cache[path];
    if (cached != null &&
        stat != null &&
        cached.modified == stat.modified &&
        cached.size == stat.size) {
      // Re-insert so eviction drops the least recently used face.
      _cache
        ..remove(path)
        ..[path] = cached;
      return cached.font;
    }
    if (stat != null && stat.size > maxFontBytes) {
      warnings.add('${p.basename(path)} is too large to be a font.');
      return null;
    }
    ShxFont? font;
    try {
      final bytes = File(path).readAsBytesSync();
      final parsed = ShxFont.parse(bytes, fileName: p.basename(path));
      font = parsed.isEmpty ? null : parsed;
    } on FileSystemException {
      font = null;
    }
    _cache[path] = _CachedShxFont(
      modified: stat?.modified,
      size: stat?.size,
      font: font,
    );
    _trimCache();
    return font;
  }

  void _trimCache() {
    while (_cache.length > maxParsedFonts) {
      _cache.remove(_cache.keys.first);
    }
  }
}

class _CachedShxFont {
  const _CachedShxFont({
    required this.modified,
    required this.size,
    required this.font,
  });

  final DateTime? modified;
  final int? size;
  final ShxFont? font;
}

/// Finds font folders that belong to an installed CAD application.
///
/// Only folders that actually hold a `.shx` are returned, so the settings page
/// never offers an empty `Fonts` directory. The result is cached for the
/// session: installing a CAD application while FanCAD runs is a restart case,
/// and a repeated disk walk on every drawing open is not worth it.
class ShxFontDiscovery {
  static List<String>? _sessionCache;

  static void resetSessionCache() {
    _sessionCache = null;
  }

  /// Public probe for a selected folder.
  static Future<bool> hasShx(String path) => _hasShx(path);

  /// Accepts a folder or the install root above it.
  ///
  /// Users usually browse to `GstarCAD 2024` rather than its `Fonts` child.
  /// Landing on the root is not an error; the face is one level down.
  static Future<String> resolveFontDirectory(String path) async {
    final trimmed = path.trim();
    if (trimmed.isEmpty) return trimmed;
    if (await _hasShx(trimmed)) return trimmed;
    for (final name in const ['Fonts', 'fonts', 'SUPPORT', 'support']) {
      final candidate = p.join(trimmed, name);
      if (await _hasShx(candidate)) return candidate;
    }
    return trimmed;
  }

  static Future<List<String>> installed({
    Map<String, String>? environment,
    ShxPlatform? platform,
    String? home,
  }) async {
    final cached = _sessionCache;
    if (cached != null) return cached;
    final env = environment ?? Platform.environment;
    final os = platform ?? _currentPlatform();
    final userHome = home ?? env['HOME'] ?? env['USERPROFILE'] ?? '';
    final found = <String>[];
    final seen = <String>{};

    Future<void> consider(String? path) async {
      final trimmed = path?.trim() ?? '';
      if (trimmed.isEmpty) return;
      final normalized = p.normalize(p.absolute(trimmed));
      // `Fonts` and `fonts` are the same folder on Windows and macOS.
      final key = os == ShxPlatform.linux
          ? normalized
          : normalized.toLowerCase();
      if (!seen.add(key)) return;
      if (await _hasShx(normalized)) found.add(normalized);
    }

    switch (os) {
      case ShxPlatform.windows:
        for (final root in _windowsProgramRoots(env)) {
          await _scanVendorChildren(root, consider);
        }
      case ShxPlatform.macos:
        await _scanVendorChildren(
          '/Applications',
          consider,
          suffix: '.app',
          nested: const ['Contents/Resources'],
        );
      case ShxPlatform.linux:
        await _scanVendorChildren('/opt', consider);
        await _scanVendorChildren(
          p.join(userHome, '.wine', 'drive_c', 'Program Files'),
          consider,
        );
    }
    _sessionCache = found;
    return found;
  }

  static ShxPlatform _currentPlatform() {
    if (Platform.isWindows) return ShxPlatform.windows;
    if (Platform.isMacOS) return ShxPlatform.macos;
    return ShxPlatform.linux;
  }

  static List<String> _windowsProgramRoots(Map<String, String> env) => [
    for (final key in const [
      'ProgramFiles',
      'ProgramFiles(x86)',
      'ProgramW6432',
    ])
      if ((env[key] ?? '').trim().isNotEmpty) env[key]!.trim(),
  ];

  static const _vendorNames = [
    'gstar',
    'haochen',
    '浩辰',
    'autodesk',
    'autocad',
    'zwsoft',
    'zwcad',
    '中望',
    'bricsys',
    'bricscad',
    'caxa',
  ];

  /// Walks `<root>/<vendor>/<version>/Fonts` and the nested [nested] folders.
  ///
  /// Bounded on purpose: one level of vendors, one level of versions, and at
  /// most [maxVisitedDirectories] listings, so a picked install root cannot
  /// turn into a disk scan.
  static Future<void> _scanVendorChildren(
    String root,
    Future<void> Function(String?) consider, {
    String? suffix,
    List<String> nested = const [],
  }) async {
    final vendors = await _children(root);
    for (final vendor in vendors) {
      final vendorName = p.basename(vendor).toLowerCase();
      if (!_vendorNames.any(vendorName.contains)) continue;
      await consider(p.join(vendor, 'Fonts'));
      await consider(p.join(vendor, 'fonts'));
      for (final nestedPath in nested) {
        await consider(p.join(vendor, nestedPath, 'Fonts'));
        await consider(p.join(vendor, nestedPath, 'fonts'));
      }
      final versions = await _children(vendor);
      for (final version in versions) {
        if (suffix != null && !version.toLowerCase().endsWith(suffix)) {
          continue;
        }
        await consider(p.join(version, 'Fonts'));
        await consider(p.join(version, 'fonts'));
        for (final nestedPath in nested) {
          await consider(p.join(version, nestedPath, 'Fonts'));
          await consider(p.join(version, nestedPath, 'fonts'));
        }
      }
    }
  }

  static Future<List<String>> _children(String root) async {
    try {
      final folder = Directory(root);
      if (!folder.existsSync()) return const [];
      final children = <String>[];
      await for (final entity in folder.list(followLinks: false)) {
        if (entity is Directory) children.add(entity.path);
        if (children.length >= 200) break;
      }
      return children;
    } on FileSystemException {
      return const [];
    }
  }

  static Future<bool> _hasShx(String path) async {
    try {
      final folder = Directory(path);
      if (!folder.existsSync()) return false;
      await for (final entity in folder.list(followLinks: true)) {
        if (entity is File &&
            p.basename(entity.path).toLowerCase().endsWith('.shx')) {
          return true;
        }
      }
    } on FileSystemException {
      return false;
    }
    return false;
  }
}

/// Owns the SHX table the renderer and the commands read.
///
/// The table lives outside Riverpod state because it is a mutable cache of
/// parsed faces; [ShxFontsModel.revision] is what a canvas watches.
@Riverpod(keepAlive: true)
class ShxFontsNotifier extends _$ShxFontsNotifier {
  late final ShxFontCatalog _catalog = ShxFontCatalog();

  String? _drawingPath;
  List<String> _requiredMain = const [];
  List<String> _requiredBig = const [];
  String _lastKey = '';
  int _generation = 0;
  bool _disposed = false;
  final _scans =
      <String, ({Future<ShxFontScan> pending, ShxFontScan? ready})>{};

  ShxFontTable tableFor(String? drawingPath) =>
      _scans[_drawingDirectory(drawingPath)]?.ready?.table ??
      const ShxFontTable();

  Future<ShxFontTable> loadTableFor(String? drawingPath) async =>
      (await _scanFor(drawingPath)).table;

  Future<ShxFontScan> _scanFor(String? drawingPath) async {
    final directory = _drawingDirectory(drawingPath);
    final cached = _scans.remove(directory);
    final pending = cached?.pending ?? _scan(directory);
    _scans[directory] = (pending: pending, ready: cached?.ready);
    if (_scans.length > 32) {
      final active = _drawingDirectory(_drawingPath);
      _scans.remove(_scans.keys.firstWhere((key) => key != active));
    }
    try {
      final scan = await pending;
      if (identical(_scans[directory]?.pending, pending)) {
        _scans[directory] = (pending: pending, ready: scan);
      }
      return scan;
    } catch (_) {
      if (identical(_scans[directory]?.pending, pending))
        _scans.remove(directory);
      rethrow;
    }
  }

  Future<ShxFontScan> _scan(String directory) async {
    final fonts = ref.read(appSettingsProvider).fonts.load();
    final support = ref.read(settingsProvider).file?.parent.path;
    final detected = fonts.detectInstalled
        ? await ShxFontDiscovery.installed(environment: _catalog.environment)
        : const <String>[];
    return _catalog.scan(_roots(fonts, detected, directory, support));
  }

  static String _drawingDirectory(String? drawingPath) {
    final absolute = _absolute(drawingPath);
    return absolute.isEmpty ? '' : p.dirname(absolute);
  }

  @override
  ShxFontsModel build() {
    ref.onDispose(() => _disposed = true);
    return const ShxFontsModel();
  }

  /// Rebuilds the table for [drawingPath] and the settings as they are now.
  ///
  /// [requiredMain] and [requiredBig] are the STYLE fonts of the open drawing.
  /// They are preloaded so the first frame does not parse a file mid-paint, and
  /// the ones the scan did not find are reported as missing. Passing null keeps
  /// the previous drawing's list, which is what a settings change wants.
  Future<ShxFontsModel> reload({
    String? drawingPath,
    Iterable<String>? requiredMain,
    Iterable<String>? requiredBig,
    bool force = false,
  }) async {
    if (_disposed) return const ShxFontsModel();
    if (drawingPath != null) {
      // An empty path means "no drawing", which must drop the folder the
      // closed drawing used to contribute.
      final trimmed = drawingPath.trim();
      _drawingPath = trimmed.isEmpty ? null : trimmed;
    }
    if (requiredMain != null) _requiredMain = [...requiredMain];
    if (requiredBig != null) _requiredBig = [...requiredBig];

    final directory = _drawingDirectory(_drawingPath);
    final key = [
      _drawingPath ?? '',
      ..._requiredMain.map((name) => 'm:$name'),
      ..._requiredBig.map((name) => 'b:$name'),
    ].join('|');
    if (!force &&
        key == _lastKey &&
        !state.scanning &&
        _scans[directory]?.ready != null) {
      return state;
    }
    _lastKey = key;
    final token = ++_generation;
    state = state.copyWith(scanning: true);
    if (force) _scans.clear();
    final scan = await _scanFor(_drawingPath);
    if (_disposed) return const ShxFontsModel();
    // A newer reload wins. The losing scan must not publish its table or
    // families: two reloads overlap at startup (workspace build + open) and
    // the older one could otherwise leave the canvas on an empty table.
    if (token != _generation) return state;
    scan.table.preload([..._requiredMain, ..._requiredBig]);

    // A file on disk is not a face the renderer can use: it may be empty,
    // truncated or too large. Preload has parsed the STYLE faces already, so
    // asking the table is the accurate test and costs no extra read.
    bool missing(String family) => scan.table.lookup(family) == null;

    state = ShxFontsModel(
      revision: state.revision + 1,
      directories: scan.directories,
      loadedFamilies: scan.loadedFamilies,
      families: scan.families,
      missingMainFonts: [
        for (final family in _requiredMain)
          if (missing(family)) family,
      ],
      missingBigFonts: [
        for (final family in _requiredBig)
          if (missing(family)) family,
      ],
      warnings: scan.warnings.toList(),
      scanning: false,
      drawingPath: _drawingPath,
    );
    return state;
  }

  /// The full search path, in priority order.
  List<ShxFontDirectoryModel> _roots(
    FontsModel fonts,
    List<String> detected,
    String directory,
    String? support,
  ) {
    final roots = <ShxFontDirectoryModel>[];
    final seen = <String>{};

    void add(String? raw, ShxFontOrigin origin) {
      final path = _absolute(raw);
      if (path.isEmpty) return;
      if (!seen.add(_pathKey(path))) return;
      roots.add(ShxFontDirectoryModel(path: path, origin: origin));
    }

    if (directory.isNotEmpty) {
      // A drawing's own fonts always beat a configured folder.
      add(directory, ShxFontOrigin.drawing);
      add(p.join(directory, 'fonts'), ShxFontOrigin.drawing);
    }

    final imported = support == null
        ? null
        : p.join(support, 'fonts', 'imported');
    if (imported != null && Directory(imported).existsSync()) {
      add(imported, ShxFontOrigin.imported);
    }

    for (final dir in fonts.shxDirectories) {
      add(dir, ShxFontOrigin.user);
    }
    for (final dir in detected) {
      add(dir, ShxFontOrigin.detected);
    }
    final separator = Platform.isWindows ? ';' : ':';
    final extra = _catalog.environment[shxFontsEnvPath] ?? '';
    for (final part in extra.split(separator)) {
      add(part, ShxFontOrigin.environment);
    }
    return roots;
  }

  static String _absolute(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) return '';
    return p.normalize(p.absolute(trimmed));
  }

  static String _pathKey(String path) =>
      Platform.isWindows || Platform.isMacOS ? path.toLowerCase() : path;
}
