import 'dart:io';

import 'package:path/path.dart' as p;

/// Readable label for a font directory.
///
/// On macOS, CAD bundles store fonts at `<App>.app/Contents/Resources/Fonts`;
/// showing `<App>.app/Fonts` instead of `Resources/Fonts` tells the user which
/// CAD install the folder came from.
String shxFontFolderName(String path) {
  final parts = p.split(path);
  final name = p.basename(path);
  if (name.isEmpty) return path;
  for (final part in parts.reversed) {
    if (part.toLowerCase().endsWith('.app') && part != name) {
      return '$part/$name';
    }
  }
  final parent = p.basename(p.dirname(path));
  if (parent.isEmpty || parent == path || parent == '.') return name;
  return '$parent/$name';
}

/// [path] with the home directory collapsed to `~`, for a row subtitle.
String shxFontShortPath(String path) {
  final home =
      Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'] ?? '';
  if (home.isNotEmpty && path.startsWith(home)) {
    return '~${path.substring(home.length)}';
  }
  return path;
}
