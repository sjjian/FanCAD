import 'dart:io';

import 'package:path/path.dart' as p;

/// Path rules shared by the font sources.
///
/// Windows and macOS resolve case-insensitively, so `/Fonts` and `/fonts` are
/// one folder there; Linux compares exactly. Keeping the rule in one place is
/// what stops the service and the settings page from disagreeing about whether
/// two rows are the same folder.

/// Whether [a] and [b] name the same folder.
bool sameFontPath(String a, String b) {
  final left = p.normalize(a.trim());
  final right = p.normalize(b.trim());
  if (Platform.isWindows || Platform.isMacOS) {
    return left.toLowerCase() == right.toLowerCase();
  }
  return left == right;
}

/// Absolute, normalized form of [raw], or an empty string when it is blank.
String fontAbsolutePath(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '';
  return p.normalize(p.absolute(trimmed));
}
