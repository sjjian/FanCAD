import 'dart:io';

import 'package:file_selector/file_selector.dart' as picker;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'platform_host.g.dart';

/// The desktop shell: the folder picker, the file manager and the browser.
///
/// Screen code never starts a process or opens a native dialog itself, so a
/// widget test can swap in a fake and stay off the real desktop.
abstract interface class PlatformHost {
  /// Native folder picker; null when the user cancelled.
  Future<String?> pickDirectory();

  /// Opens [path] in the file manager, creating the folder when it is missing.
  Future<void> revealDirectory(String path);

  /// Shows [path] inside its parent folder, selecting it when the platform can.
  Future<void> revealFile(String path);

  /// Opens [url] in the default browser.
  Future<void> openUrl(String url);
}

class DesktopPlatformHost implements PlatformHost {
  const DesktopPlatformHost();

  @override
  Future<String?> pickDirectory() => picker.getDirectoryPath();

  @override
  Future<void> revealDirectory(String path) async {
    final target = Directory(path);
    if (!target.existsSync()) {
      try {
        await target.create(recursive: true);
      } on FileSystemException {
        return;
      }
    }
    if (Platform.isMacOS) {
      await Process.start('open', [path]);
    } else if (Platform.isWindows) {
      await Process.start('explorer', [path]);
    } else {
      await Process.start('xdg-open', [path]);
    }
  }

  @override
  Future<void> revealFile(String path) async {
    if (Platform.isMacOS) {
      await Process.start('open', ['-R', path]);
    } else if (Platform.isWindows) {
      await Process.start('explorer', ['/select,', path]);
    } else {
      await Process.start('xdg-open', [File(path).parent.path]);
    }
  }

  @override
  Future<void> openUrl(String url) async {
    if (Platform.isMacOS) {
      await Process.start('open', [url]);
    } else if (Platform.isWindows) {
      await Process.start('cmd', ['/c', 'start', '', url]);
    } else {
      await Process.start('xdg-open', [url]);
    }
  }
}

@Riverpod(keepAlive: true)
PlatformHost platformHost(Ref ref) => const DesktopPlatformHost();
