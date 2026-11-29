import 'package:meta/meta.dart';

import 'shx_font.dart';

/// Looks up a parsed SHX face by the STYLE `fontFamily`.
///
/// `txt`, `txt.shx` and `TXT.SHX` are the same key. The table only holds
/// fonts the caller already parsed; core does not search the disk.
///
/// A directory with hundreds of SHX files must not parse all of them when a
/// drawing opens, so [ShxFontTable.lazy] keeps the file paths and parses a
/// face only the first time a drawing actually asks for it.
@immutable
class ShxFontTable {
  const ShxFontTable([this._byFamily = const {}]);

  /// A table that parses a face on first lookup.
  ///
  /// Keys must already be [normalizeFamily] output. A loader that throws or
  /// returns an empty font is remembered as missing, so the next lookup does
  /// not read the file again.
  factory ShxFontTable.lazy(Map<String, ShxFont? Function()> loaders) =>
      _LazyShxFontTable(loaders);

  final Map<String, ShxFont> _byFamily;

  static const ShxFontTable empty = ShxFontTable();

  bool get isEmpty => _byFamily.isEmpty;

  /// Family names this table can answer, normalized and without extension.
  Iterable<String> get families => _byFamily.keys;

  /// The named face, or null when the table has no matching non-empty font.
  ShxFont? lookup(String family) {
    if (family.isEmpty || _byFamily.isEmpty) return null;
    final key = normalizeFamily(family);
    final direct = _byFamily[key] ?? _byFamily[family];
    if (direct != null) return direct.isEmpty ? null : direct;
    for (final entry in _byFamily.entries) {
      if (normalizeFamily(entry.key) == key) {
        return entry.value.isEmpty ? null : entry.value;
      }
    }
    return null;
  }

  /// Parses [families] now rather than during the first paint.
  ///
  /// An eager table has nothing to do; a lazy one reads the listed files so
  /// opening a drawing pays one bounded cost and the first frame stays even.
  void preload(Iterable<String> families) {}

  static String normalizeFamily(String family) {
    var name = family.trim().toLowerCase();
    if (name.endsWith('.shx')) {
      name = name.substring(0, name.length - 4);
    }
    return name;
  }
}

class _LazyShxFontTable extends ShxFontTable {
  _LazyShxFontTable(this._loaders) : super(const {});

  final Map<String, ShxFont? Function()> _loaders;
  final Map<String, ShxFont?> _parsed = {};

  @override
  bool get isEmpty => _loaders.isEmpty;

  @override
  Iterable<String> get families => _loaders.keys;

  @override
  ShxFont? lookup(String family) {
    if (family.isEmpty || _loaders.isEmpty) return null;
    final key = ShxFontTable.normalizeFamily(family);
    if (_parsed.containsKey(key)) return _usable(_parsed[key]);
    final loader = _loaders[key];
    if (loader == null) {
      _parsed[key] = null;
      return null;
    }
    final font = _parse(loader);
    _parsed[key] = font;
    return _usable(font);
  }

  @override
  void preload(Iterable<String> families) {
    for (final family in families) {
      lookup(family);
    }
  }

  static ShxFont? _parse(ShxFont? Function() loader) {
    try {
      return loader();
    } catch (_) {
      // A broken file must not break a frame: the run falls back to TTF.
      return null;
    }
  }

  static ShxFont? _usable(ShxFont? font) =>
      font == null || font.isEmpty ? null : font;
}
