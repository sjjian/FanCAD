import 'package:desktop_open_files/desktop_open_files.dart';
import 'package:fancad/fancad.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Localized [Workbench] so widget tests can switch language from settings.
class LocalizedWorkbench extends ConsumerWidget {
  const LocalizedWorkbench({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appearance = ref.watch(appearanceNotifierProvider);
    final language = appearance.language;
    final themeMode = switch (appearance.theme) {
      ThemePreference.light => ThemeMode.light,
      ThemePreference.system => ThemeMode.system,
      ThemePreference.dark => ThemeMode.dark,
    };
    return MaterialApp(
      theme: FanCadTheme.light(),
      darkTheme: FanCadTheme.dark(),
      themeMode: themeMode,
      locale: Locale(language),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Workbench(),
    );
  }
}

/// In-memory settings and a stub importer. Does not pump a widget.
ProviderContainer workbenchContainer({SettingsStore? settings}) {
  final container = ProviderContainer(
    overrides: [
      settingsProvider.overrideWithValue(settings ?? SettingsStore.inMemory()),
      drawingFilesProvider.overrideWithValue(const DrawingFileService()),
      // The drawing service has no state; tests that open or save a drawing
      // use their own temporary files.
      // No startup timer in tests: the update check itself is a no-op with an
      // in-memory settings store.
      updateStartupDelayProvider.overrideWithValue(Duration.zero),
    ],
  );
  addTearDown(container.dispose);
  final workspace = container.read(workspaceNotifierProvider.notifier);
  container
      .read(commandRuntimeProvider)
      .bind(CommandInteractionHost(workspace));
  return container;
}

/// In-memory settings, a stub importer, and a pumped [Workbench].
Future<ProviderContainer> pumpWorkbench(
  WidgetTester tester, {
  SettingsStore? settings,
  Size size = const Size(1600, 1000),
  bool document = false,
  void Function(ProviderContainer container)? prepare,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  addTearDown(debugResetSettingsDialog);

  final container = workbenchContainer(settings: settings);
  if (document) {
    container.read(workspaceNotifierProvider.notifier).newDocument();
  }
  prepare?.call(container);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const LocalizedWorkbench(),
    ),
  );
  await tester.pump();
  return container;
}

/// Pumps [FanCadApp] the way a cold start does: no argv files, no untitled tab.
Future<ProviderContainer> pumpFanCadApp(
  WidgetTester tester, {
  SettingsStore? settings,
  Size size = const Size(1600, 1000),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  addTearDown(debugResetSettingsDialog);

  final opens = DesktopOpenFiles(
    channel: const MethodChannel('desktop_open_files_test'),
  );
  addTearDown(opens.dispose);

  final container = workbenchContainer(settings: settings);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: FanCadApp(openFiles: opens),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}
