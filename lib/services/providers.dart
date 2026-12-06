import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_extension/fancad_extension.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../storage/app_settings.dart';
import '../storage/settings.dart';
import 'clipboard.dart';
import 'command/locked_skips.dart';
import 'text_search.dart';

part 'providers.g.dart';

/// Riverpod wiring for the application.
///
/// Leaf stores live here. Each module Notifier is in its own file; screens
/// subscribe with `select`, not a second provider tree.

/// Provided by the app at startup, after settings have been loaded from disk.
@Riverpod(keepAlive: true)
SettingsStore settings(Ref ref) =>
    throw StateError('settingsProvider must be overridden at startup');

/// Service-internal bag. Screen watches typed providers, not this.
@Riverpod(keepAlive: true)
AppSettings appSettings(Ref ref) => AppSettings(ref.watch(settingsProvider));

/// Drawing file access. Tests override it when they need a paused service.
@Riverpod(keepAlive: true)
DrawingFileService drawingFiles(Ref ref) => const DrawingFileService();

@Riverpod(keepAlive: true)
CommandRegistry commandRegistry(Ref ref) {
  final registry = CommandRegistry(decorateResult: noteLockedSkips);
  ref.onDispose(registry.dispose);
  return registry;
}

@Riverpod(keepAlive: true)
ClipboardStore clipboard(Ref ref) => ClipboardStore();

@Riverpod(keepAlive: true)
TextSearchService textSearchService(Ref ref) => const DrawingTextSearch();

/// Where saved extensions live (`extensions/*.js`). Overridden at startup with
/// a real path, and left empty in tests so a test run never reads the user's
/// files.
@Riverpod(keepAlive: true)
String extensionsDirectory(Ref ref) => '';

/// Builds the worker extensions run on. Called again when a wedged worker is
/// dropped. Overridden in tests with [LocalTransport].
@Riverpod(keepAlive: true)
ExtensionTransport Function() extensionTransport(Ref ref) =>
    () => IsolateTransport(debugName: 'fancad.extensions');
