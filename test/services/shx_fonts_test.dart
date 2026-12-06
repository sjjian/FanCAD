import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fancad/services/fonts.dart';
import 'package:fancad/services/providers.dart';
import 'package:fancad/services/shx_fonts.dart';
import 'package:fancad/storage/settings.dart';
import 'package:fancad_test/fancad_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

List<int> _u16(int value) => [value & 0xFF, (value >> 8) & 0xFF];

List<int> _u32(int value) => [
  value & 0xFF,
  (value >> 8) & 0xFF,
  (value >> 16) & 0xFF,
  (value >> 24) & 0xFF,
];

/// A real-layout `AutoCAD-86 unifont` buffer.
Uint8List _shx({
  required List<(int code, String name, List<int> data)> glyphs,
  int above = 8,
}) {
  final record = <int>[...latin1.encode('TXT'), 0, above, 2, 2, 0, 0, 0];
  final out = <int>[
    ...latin1.encode('AutoCAD-86 unifont 1.0'),
    0x0D,
    0x0A,
    0x1A,
    ..._u32(glyphs.length + 1),
    ..._u16(record.length),
    ...record,
  ];
  for (final (code, name, data) in glyphs) {
    final payload = <int>[...latin1.encode(name), 0, ...data];
    out
      ..addAll(_u16(code))
      ..addAll(_u16(payload.length))
      ..addAll(payload);
  }
  return Uint8List.fromList(out);
}

Uint8List _fontBytes(int code, String name) => _shx(
  glyphs: [
    (code, name, [1, 0x40, 0]),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ShxFontCatalog.scan', () {
    test('the first folder wins a family', () async {
      final first = tempDir(prefix: 'fancad-shx-a');
      final second = tempDir(prefix: 'fancad-shx-b');
      File(p.join(first.path, 'txt.shx')).writeAsBytesSync(_fontBytes(65, 'A'));
      File(
        p.join(second.path, 'txt.shx'),
      ).writeAsBytesSync(_fontBytes(66, 'B'));

      final catalog = ShxFontCatalog();
      final scan = await catalog.scan([first.path, second.path]);

      expect(scan.table.families, ['txt']);
      expect(scan.table.lookup('txt')?.glyph(65)?.name, 'A');
      expect(scan.table.lookup('txt')?.glyph(66), isNull);
    });

    test('a missing or empty folder contributes nothing', () async {
      final empty = tempDir(prefix: 'fancad-shx-empty');
      File(p.join(empty.path, 'notes.txt')).writeAsStringSync('not a font');
      final missing = p.join(empty.path, 'gone');

      final scan = await ShxFontCatalog().scan([empty.path, missing]);

      expect(scan.table.families, isEmpty);
      expect(scan.table.isEmpty, isTrue);
    });

    test('a truncated file is indexed but never parsed into glyphs', () async {
      final dir = tempDir(prefix: 'fancad-shx-truncated');
      File(p.join(dir.path, 'txt.shx')).writeAsBytesSync(Uint8List(0));

      final scan = await ShxFontCatalog().scan([dir.path]);

      expect(scan.table.families, ['txt']);
      expect(scan.table.lookup('txt'), isNull);
    });

    test('the parsed face is reused until the file changes', () async {
      final dir = tempDir(prefix: 'fancad-shx-cache');
      final file = File(p.join(dir.path, 'txt.shx'))
        ..writeAsBytesSync(_fontBytes(65, 'A'));
      final catalog = ShxFontCatalog();

      final first = await catalog.scan([dir.path]);
      expect(first.table.lookup('txt')?.glyph(65)?.name, 'A');

      // The second face is larger on purpose: a size change is a reliable
      // cache miss even on a filesystem with one-second mtime resolution.
      file.writeAsBytesSync(
        _shx(
          glyphs: [
            (66, 'B', [1, 8, 4, 0, 0]),
            (67, 'C', [1, 8, 4, 0, 0]),
          ],
        ),
      );
      final second = await catalog.scan([dir.path]);
      expect(second.table.lookup('txt')?.glyph(66)?.name, 'B');
      expect(second.table.lookup('txt')?.glyph(65), isNull);
    });
  });

  group('ShxFontDiscovery', () {
    tearDown(ShxFontDiscovery.resetSessionCache);

    test('an install root resolves to its Fonts child', () async {
      final root = tempDir(prefix: 'fancad-shx-root');
      final fonts = Directory(p.join(root.path, 'Fonts'))..createSync();
      File(p.join(fonts.path, 'txt.shx')).writeAsBytesSync(_fontBytes(65, 'A'));

      expect(
        await ShxFontDiscovery.resolveFontDirectory(root.path),
        fonts.path,
      );
    });

    test('a Windows install contributes only folders with .shx', () async {
      final programs = tempDir(prefix: 'fancad-shx-programs');
      final gstar = Directory(
        p.join(programs.path, 'Gstarsoft', 'GstarCAD 2024', 'Fonts'),
      )..createSync(recursive: true);
      File(p.join(gstar.path, 'txt.shx')).writeAsBytesSync(_fontBytes(65, 'A'));
      final empty = Directory(
        p.join(programs.path, 'Autodesk', 'AutoCAD 2024', 'Fonts'),
      )..createSync(recursive: true);
      File(p.join(empty.path, 'readme.txt')).writeAsStringSync('no fonts');

      final found = await ShxFontDiscovery.installed(
        platform: ShxPlatform.windows,
        environment: {'ProgramFiles': programs.path},
        home: programs.path,
      );

      expect(found, [gstar.path]);
    });
  });

  group('Fonts library sync', () {
    ({ProviderContainer container, Directory support, FontsNotifier fonts})
    libraryHost({String? active, List<String> discovered = const []}) {
      final support = tempDir(prefix: 'fancad-font-library');
      final settings = SettingsStore(
        file: File(p.join(support.path, 'settings.json')),
        initial: {
          SettingsKeys.shxActiveDirectory: ?active,
          SettingsKeys.shxDiscoveredDirectories: discovered,
          SettingsKeys.shxInitialDiscoveryDone: true,
        },
      );
      final container = ProviderContainer(
        overrides: [settingsProvider.overrideWithValue(settings)],
      );
      addTearDown(container.dispose);
      return (
        container: container,
        support: support,
        fonts: container.read(fontsNotifierProvider.notifier),
      );
    }

    test('copies the active folder into the library', () async {
      final folder = tempDir(prefix: 'fancad-source-a');
      File(
        p.join(folder.path, 'txt.shx'),
      ).writeAsBytesSync(_fontBytes(65, 'A'));
      File(
        p.join(folder.path, 'romans.shx'),
      ).writeAsBytesSync(_fontBytes(82, 'R'));
      final host = libraryHost(active: folder.path);

      final copied = await host.fonts.sync();
      final library = Directory(p.join(host.support.path, 'fonts'));
      expect(File(p.join(library.path, 'txt.shx')).existsSync(), isTrue);
      expect(File(p.join(library.path, 'romans.shx')).existsSync(), isTrue);
      expect(copied, 2);

      final notifier = host.container.read(shxFontsNotifierProvider.notifier);
      await notifier.reload(
        drawingPath: '',
        requiredMain: const ['txt.shx', 'romans.shx'],
      );
      expect(notifier.tableFor().families.length, 2);
      expect(notifier.tableFor().lookup('txt')?.glyph(65)?.name, 'A');
    });

    test('switching the source drops the old faces', () async {
      final first = tempDir(prefix: 'fancad-source-a');
      final second = tempDir(prefix: 'fancad-source-b');
      File(p.join(first.path, 'txt.shx')).writeAsBytesSync(_fontBytes(65, 'A'));
      File(
        p.join(second.path, 'romans.shx'),
      ).writeAsBytesSync(_fontBytes(82, 'R'));
      final host = libraryHost(active: first.path);
      await host.fonts.sync();
      final library = Directory(p.join(host.support.path, 'fonts'));
      expect(File(p.join(library.path, 'txt.shx')).existsSync(), isTrue);

      await host.fonts.useDirectory(second.path);

      expect(File(p.join(library.path, 'romans.shx')).existsSync(), isTrue);
      expect(File(p.join(library.path, 'txt.shx')).existsSync(), isFalse);
    });

    test('an unchanged library does not bump the revision', () async {
      final root = tempDir(prefix: 'fancad-source');
      File(p.join(root.path, 'txt.shx')).writeAsBytesSync(_fontBytes(65, 'A'));
      final host = libraryHost(active: root.path);
      await host.fonts.sync();
      final notifier = host.container.read(shxFontsNotifierProvider.notifier);

      final first = await notifier.reload(
        drawingPath: '',
        requiredMain: const ['txt.shx'],
      );
      final second = await notifier.reload(
        drawingPath: '',
        requiredMain: const ['txt.shx'],
      );

      expect(notifier.tableFor().families.length, 1);
      expect(second.revision, first.revision);
    });

    test('a face that parses empty is reported missing', () async {
      final root = tempDir(prefix: 'fancad-source-empty');
      File(p.join(root.path, 'txt.shx')).writeAsBytesSync([1, 2, 3, 4]);
      final host = libraryHost(active: root.path);
      await host.fonts.sync();

      final notifier = host.container.read(shxFontsNotifierProvider.notifier);
      final status = await notifier.reload(
        drawingPath: '',
        requiredMain: const ['txt.shx'],
        requiredBig: const ['big.shx'],
      );

      expect(notifier.tableFor().families.length, 1);
      expect(status.missingMainFonts, ['txt.shx']);
      expect(status.missingBigFonts, ['big.shx']);
    });

    test('source counts follow the folders', () async {
      final first = tempDir(prefix: 'fancad-source-a');
      final second = tempDir(prefix: 'fancad-source-b');
      File(p.join(first.path, 'txt.shx')).writeAsBytesSync(_fontBytes(65, 'A'));
      File(
        p.join(second.path, 'romans.shx'),
      ).writeAsBytesSync(_fontBytes(82, 'R'));
      final host = libraryHost(
        active: first.path,
        discovered: [first.path, second.path],
      );

      await host.fonts.sync();

      final counts = host.container.read(fontSourceCountsProvider).counts;
      expect(counts[first.path], 1);
      expect(counts[second.path], 1);
    });

    test('matches missing SHX fonts against discovered folders', () async {
      final first = tempDir(prefix: 'fancad-cand-a');
      final second = tempDir(prefix: 'fancad-cand-b');
      File(
        p.join(first.path, 'gbcbig.shx'),
      ).writeAsBytesSync(_fontBytes(65, 'A'));
      File(
        p.join(second.path, 'gbcbig.shx'),
      ).writeAsBytesSync(_fontBytes(65, 'A'));
      File(
        p.join(second.path, 'hztxt.shx'),
      ).writeAsBytesSync(_fontBytes(66, 'B'));

      final host = libraryHost();
      await host.fonts.addDiscoveredDirectories([first.path, second.path]);

      final matches = await host.fonts.matchDiscoveredForMissing([
        'gbcbig.shx',
        'hztxt.shx',
        'missing.shx',
      ]);

      expect(matches.length, 2);
      expect(matches.first.path, second.path);
      expect(matches.first.matchedFonts, ['gbcbig.shx', 'hztxt.shx']);
      expect(matches.last.path, first.path);
      expect(matches.last.matchedFonts, ['gbcbig.shx']);
    });

    test(
      'reset clears the source and the library but keeps discovered',
      () async {
        final root = tempDir(prefix: 'fancad-source-reset');
        File(
          p.join(root.path, 'txt.shx'),
        ).writeAsBytesSync(_fontBytes(65, 'A'));
        final host = libraryHost(active: root.path);
        await host.fonts.addDiscoveredDirectories([root.path]);
        await host.fonts.sync();
        final library = File(p.join(host.support.path, 'fonts', 'txt.shx'));
        expect(library.existsSync(), isTrue);

        await host.fonts.reset();

        expect(host.fonts.state.activeDirectory, isNull);
        // Discovery already ran for this machine, so the list keeps its folders.
        expect(host.fonts.state.discoveredDirectories, contains(root.path));
        expect(host.fonts.state.initialDiscoveryDone, isTrue);
        expect(library.existsSync(), isFalse);
        expect(
          host.container.read(fontSourceCountsProvider).counts[root.path],
          1,
        );

        final notifier = host.container.read(shxFontsNotifierProvider.notifier);
        await notifier.reload(drawingPath: '', requiredMain: const ['txt.shx']);
        expect(notifier.tableFor().families, isEmpty);
      },
    );
  });
}
