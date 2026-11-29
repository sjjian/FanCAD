import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fancad/fancad.dart';
import 'package:fancad_test/fancad_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

Uint8List _shxFont() {
  final record = <int>[...latin1.encode('TXT'), 0, 8, 2, 2, 0, 0, 0];
  final payload = <int>[...latin1.encode(''), 0, 1, 0x40, 0];
  return Uint8List.fromList([
    ...latin1.encode('AutoCAD-86 unifont 1.0'),
    0x0D,
    0x0A,
    0x1A,
    2,
    0,
    0,
    0,
    record.length & 0xFF,
    (record.length >> 8) & 0xFF,
    ...record,
    65,
    0,
    payload.length & 0xFF,
    (payload.length >> 8) & 0xFF,
    ...payload,
  ]);
}

void main() {
  tearDown(ShxFontDiscovery.resetSessionCache);

  testWidgets('a picked folder is scanned and missing faces are named', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final folder = tempDir(prefix: 'fancad-fonts-page');
    File(p.join(folder.path, 'txt.shx')).writeAsBytesSync(_shxFont());
    final settings = SettingsStore.inMemory({
      SettingsKeys.detectShxFonts: false,
    });
    var picked = 0;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [settingsProvider.overrideWithValue(settings)],
        child: MaterialApp(
          theme: FanCadTheme.dark(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: FontsPage(
              pickDirectory: () async {
                picked += 1;
                return folder.path;
              },
            ),
          ),
        ),
      ),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(FontsPage)),
    );

    expect(find.byKey(const Key('fonts-empty')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('fonts-add')));
    // The scan reads the real filesystem, which a fake-async widget test does
    // not advance on its own.
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('fonts-add')));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();

    expect(picked, 1, reason: 'the add button opens the picker');
    expect(settings.getStringList(SettingsKeys.shxFontDirectories), [
      folder.path,
    ]);
    expect(find.byKey(Key('fonts-dir-${folder.path}')), findsOneWidget);
    expect(find.text('SHX fonts loaded: 1'), findsOneWidget);

    await tester.runAsync(() async {
      await container
          .read(shxFontsNotifierProvider.notifier)
          .reload(
            requiredMain: const ['isocp.shx'],
            requiredBig: const ['chineset.shx'],
          );
    });
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('fonts-missing')), findsOneWidget);
    expect(find.text('This drawing needs isocp.shx'), findsOneWidget);
    expect(find.text('Missing big fonts: chineset.shx'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.byKey(Key('fonts-remove-${folder.path}')));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();

    expect(settings.getStringList(SettingsKeys.shxFontDirectories), isEmpty);
    expect(find.byKey(const Key('fonts-empty')), findsOneWidget);
    expect(find.text('SHX fonts loaded: 0'), findsOneWidget);
  });

  testWidgets('a folder with no .shx says so instead of showing a count', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final folder = tempDir(prefix: 'fancad-fonts-empty');
    File(p.join(folder.path, 'readme.txt')).writeAsStringSync('no fonts');
    final settings = SettingsStore.inMemory({
      SettingsKeys.detectShxFonts: false,
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [settingsProvider.overrideWithValue(settings)],
        child: MaterialApp(
          theme: FanCadTheme.dark(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: FontsPage(pickDirectory: () async => folder.path),
          ),
        ),
      ),
    );

    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('fonts-add')));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();

    expect(find.text('No .shx files here'), findsOneWidget);
    expect(find.text('SHX fonts loaded: 0'), findsOneWidget);
  });
}
