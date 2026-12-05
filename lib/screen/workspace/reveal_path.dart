import 'dart:io';

/// Shows [path] in the platform file manager, selecting it when supported.
Future<void> revealPathOnDisk(String path) async {
  try {
    if (Platform.isMacOS) {
      await Process.start('open', ['-R', path]);
    } else if (Platform.isWindows) {
      await Process.start('explorer', ['/select,', path]);
    } else {
      await Process.start('xdg-open', [File(path).parent.path]);
    }
  } catch (_) {}
}
