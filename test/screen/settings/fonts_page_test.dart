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

class _Host {
  _Host(this.support, this.settings, this.container);

  final Directory support;
  final SettingsStore settings;
  final ProviderContainer container;
}

/// Records the shell actions the page asks for instead of touching the desktop.
class _FakePlatformHost implements PlatformHost {
  _FakePlatformHost({this.directory});

  final String? directory;
  String? revealed;

  @override
  Future<String?> pickDirectory() async => directory;

  @override
  Future<void> revealDirectory(String path) async => revealed = path;

  @override
  Future<void> revealFile(String path) async {}

  @override
  Future<void> openUrl(String url) async {}
}

_Host _host({
  String? active,
  List<String> discovered = const [],
  bool initialDiscoveryDone = true,
  PlatformHost? platform,
  ShxFontScanProbe? probe,
}) {
  final support = tempDir(prefix: 'fancad-fonts-support');
  final settings = SettingsStore(
    file: File(p.join(support.path, 'settings.json')),
    initial: {
      SettingsKeys.shxActiveDirectory: ?active,
      SettingsKeys.shxDiscoveredDirectories: discovered,
      SettingsKeys.shxInitialDiscoveryDone: initialDiscoveryDone,
    },
  );
  final container = ProviderContainer(
    overrides: [
      settingsProvider.overrideWithValue(settings),
      if (platform != null)
        platformHostProvider.overrideWithValue(platform),
      if (probe != null) shxFontScanProbeProvider.overrideWithValue(probe),
    ],
  );
  addTearDown(container.dispose);
  return _Host(support, settings, container);
}

Widget _page(_Host host) {
  return UncontrolledProviderScope(
    container: host.container,
    child: MaterialApp(
      theme: FanCadTheme.dark(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(body: FontsPage()),
    ),
  );
}

/// Polls real disk work while letting the widget tree animate, then settles.
Future<void> _waitFor(
  WidgetTester tester,
  bool Function() ready, {
  Duration timeout = const Duration(seconds: 8),
}) async {
  final watch = Stopwatch()..start();
  while (!ready()) {
    if (watch.elapsed > timeout) fail('timed out waiting for the library');
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
  // Let the action's await continue and the page paint its notice/summary.
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

bool _scanIdle(_Host host) =>
    !host.container.read(shxFontsNotifierProvider).scanning;

void main() {
  tearDown(ShxFontDiscovery.resetSessionCache);

  testWidgets('a manual folder appears in the list and Use syncs it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final folder = tempDir(prefix: 'fancad-font-source');
    File(p.join(folder.path, 'txt.shx')).writeAsBytesSync(_shxFont());
    final host = _host(
      platform: _FakePlatformHost(directory: folder.path),
    );

    await tester.pumpWidget(_page(host));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('fonts-empty')), findsOneWidget);

    await tester.tap(find.byKey(const Key('fonts-manual')));
    await tester.pump(const Duration(milliseconds: 300));
    await _waitFor(
      tester,
      () =>
          host.settings
              .getStringList(SettingsKeys.shxDiscoveredDirectories)
              .isNotEmpty &&
          host.container.read(fontSourceCountsProvider).counts[folder.path] ==
              1,
    );

    expect(
      host.settings.getStringList(SettingsKeys.shxDiscoveredDirectories),
      [folder.path],
    );
    expect(host.settings.getString(SettingsKeys.shxActiveDirectory), isEmpty);
    expect(
      File(p.join(host.support.path, 'fonts', 'txt.shx')).existsSync(),
      isFalse,
    );
    expect(find.textContaining('(1)'), findsOneWidget);

    await tester.tap(find.byKey(Key('fonts-source-use-${folder.path}')));
    await _waitFor(
      tester,
      () =>
          host.settings.getString(SettingsKeys.shxActiveDirectory).isNotEmpty &&
          File(p.join(host.support.path, 'fonts', 'txt.shx')).existsSync() &&
          _scanIdle(host),
    );

    expect(host.settings.getString(SettingsKeys.shxActiveDirectory), folder.path);
    expect(
      find.byKey(Key('fonts-source-active-${folder.path}')),
      findsOneWidget,
    );
    expect(
      File(p.join(host.support.path, 'fonts', 'txt.shx')).existsSync(),
      isTrue,
    );
  });

  testWidgets('discovery lists installed folders without auto-syncing them', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final folder = tempDir(prefix: 'fancad-font-discovered');
    File(p.join(folder.path, 'txt.shx')).writeAsBytesSync(_shxFont());
    final host = _host(
      probe: ({bool refresh = false}) async => [folder.path],
    );
    await tester.pumpWidget(_page(host));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('fonts-discover')));
    await tester.pump(const Duration(milliseconds: 300));
    await _waitFor(
      tester,
      () =>
          host.settings
              .getStringList(SettingsKeys.shxDiscoveredDirectories)
              .isNotEmpty &&
          host.container.read(fontSourceCountsProvider).counts[folder.path] ==
              1,
    );

    expect(
      host.settings.getStringList(SettingsKeys.shxDiscoveredDirectories),
      [folder.path],
    );
    expect(host.settings.getString(SettingsKeys.shxActiveDirectory), isEmpty);
    expect(find.text('Added 1 sources'), findsOneWidget);
    expect(find.byKey(Key('fonts-source-use-${folder.path}')), findsOneWidget);
  });

  testWidgets('clicking Use on another folder switches the single active source', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final first = tempDir(prefix: 'fancad-font-first');
    final second = tempDir(prefix: 'fancad-font-second');
    File(p.join(first.path, 'txt.shx')).writeAsBytesSync(_shxFont());
    File(p.join(second.path, 'romans.shx')).writeAsBytesSync(_shxFont());
    final host = _host(
      active: first.path,
      discovered: [first.path, second.path],
    );
    final firstLib = File(p.join(host.support.path, 'fonts', 'txt.shx'));
    final secondLib = File(p.join(host.support.path, 'fonts', 'romans.shx'));

    await tester.pumpWidget(_page(host));
    await _waitFor(tester, () => firstLib.existsSync() && _scanIdle(host));
    expect(firstLib.existsSync(), isTrue);
    expect(
      find.byKey(Key('fonts-source-active-${first.path}')),
      findsOneWidget,
    );
    expect(find.byKey(Key('fonts-source-use-${second.path}')), findsOneWidget);

    await tester.tap(find.byKey(Key('fonts-source-use-${second.path}')));
    await _waitFor(
      tester,
      () =>
          secondLib.existsSync() &&
          !firstLib.existsSync() &&
          _scanIdle(host),
    );

    expect(host.settings.getString(SettingsKeys.shxActiveDirectory), second.path);
    expect(
      find.byKey(Key('fonts-source-active-${second.path}')),
      findsOneWidget,
    );
    expect(find.byKey(Key('fonts-source-use-${first.path}')), findsOneWidget);
  });

  testWidgets('clearing drops the selection and empties the library', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final folder = tempDir(prefix: 'fancad-font-clear');
    File(p.join(folder.path, 'txt.shx')).writeAsBytesSync(_shxFont());
    final host = _host(active: folder.path, discovered: [folder.path]);
    final library = File(p.join(host.support.path, 'fonts', 'txt.shx'));

    await tester.pumpWidget(_page(host));
    await _waitFor(tester, () => library.existsSync() && _scanIdle(host));
    expect(library.existsSync(), isTrue);

    await tester.tap(find.byKey(const Key('fonts-clear')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('fonts-clear-dialog')), findsOneWidget);

    await tester.tap(find.byKey(const Key('fonts-clear-confirm')));
    await _waitFor(
      tester,
      () =>
          host.settings.getString(SettingsKeys.shxActiveDirectory).isEmpty &&
          !library.existsSync() &&
          _scanIdle(host),
    );

    expect(host.settings.getString(SettingsKeys.shxActiveDirectory), isEmpty);
    // The discovered list survives, so the folder can be picked again.
    expect(
      host.settings.getStringList(SettingsKeys.shxDiscoveredDirectories),
      [folder.path],
    );
    expect(
      host.settings.getBool(SettingsKeys.shxInitialDiscoveryDone),
      isTrue,
    );
    expect(library.existsSync(), isFalse);
    expect(find.byKey(const Key('fonts-empty')), findsNothing);
    expect(find.byKey(Key('fonts-source-use-${folder.path}')), findsOneWidget);
    expect(find.byKey(Key('fonts-source-active-${folder.path}')), findsNothing);
  });

  testWidgets('a source option opens its folder without toggling it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final folder = tempDir(prefix: 'fancad-font-open');
    File(p.join(folder.path, 'txt.shx')).writeAsBytesSync(_shxFont());
    final platform = _FakePlatformHost();
    final host = _host(active: folder.path, platform: platform);

    await tester.pumpWidget(_page(host));
    await _waitFor(
      tester,
      () =>
          File(p.join(host.support.path, 'fonts', 'txt.shx')).existsSync() &&
          host.container.read(fontSourceCountsProvider).counts[folder.path] ==
              1 &&
          _scanIdle(host),
    );

    await tester.tap(find.byKey(Key('fonts-source-open-${folder.path}')));
    await tester.pumpAndSettle();

    expect(platform.revealed, folder.path);
    expect(host.settings.getString(SettingsKeys.shxActiveDirectory), folder.path);
  });

  testWidgets('missing SHX prompt dialog returns the chosen folder', (
    tester,
  ) async {
    String? chosen;
    final prompt = const ShxFontPromptModel(
      drawingPath: '/tmp/plan.dwg',
      missingFonts: ['gbcbig.shx', 'hztxt.shx'],
      candidates: [
        ShxFontCandidateMatchModel(
          path: '/Applications/AutoCAD 2024.app/Contents/Resources/Fonts',
          matchedFonts: ['gbcbig.shx', 'hztxt.shx'],
        ),
        ShxFontCandidateMatchModel(
          path: '/Applications/GstarCAD.app/Contents/Resources/Fonts',
          matchedFonts: ['gbcbig.shx'],
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: FanCadTheme.dark(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                chosen = await showShxFontPromptDialog(
                  context,
                  prompt: prompt,
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('shx-font-prompt-dialog')), findsOneWidget);
    expect(find.text('AutoCAD 2024.app/Fonts'), findsOneWidget);

    await tester.tap(
      find.byKey(
        const Key(
          'shx-font-prompt-candidate-/Applications/GstarCAD.app/Contents/Resources/Fonts',
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('shx-font-prompt-confirm')));
    await tester.pumpAndSettle();

    expect(
      chosen,
      '/Applications/GstarCAD.app/Contents/Resources/Fonts',
    );
  });

  test('scan warnings are shown in the active language', () async {
    final en = await AppLocalizations.delegate.load(const Locale('en'));
    final zh = await AppLocalizations.delegate.load(const Locale('zh'));
    final capped = const ShxFontWarningModel(
      kind: ShxFontWarningKind.tooManyEntries,
      path: '/tmp/fonts',
      limit: 20000,
    );

    expect(
      shxFontWarningText(capped, en),
      'Only the first 20000 files in /tmp/fonts were read.',
    );
    expect(shxFontWarningText(capped, zh), '/tmp/fonts 中只读取了前 20000 个文件。');
    expect(
      shxFontWarningText(
        const ShxFontWarningModel(
          kind: ShxFontWarningKind.tooLarge,
          path: '/tmp/fonts/huge.shx',
        ),
        en,
      ),
      'huge.shx is too large to be a font and was skipped.',
    );
  });
}
