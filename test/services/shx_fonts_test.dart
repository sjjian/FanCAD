import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fancad/models/fonts.dart';
import 'package:fancad/services/providers.dart';
import 'package:fancad/services/shx_fonts.dart';
import 'package:fancad/storage/settings.dart';
import 'package:fancad_test/fancad_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../support/workspace.dart';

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

ShxFontDirectoryModel _root(String path) =>
    ShxFontDirectoryModel(path: path, origin: ShxFontOrigin.user);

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

      final catalog = ShxFontCatalog(environment: const {});
      final scan = await catalog.scan([_root(first.path), _root(second.path)]);

      expect(scan.loadedFamilies, 1);
      expect(scan.families, ['txt']);
      expect(scan.table.lookup('txt')?.glyph(65)?.name, 'A');
      expect(scan.table.lookup('txt')?.glyph(66), isNull);
    });

    test('a missing folder and an empty folder are reported', () async {
      final empty = tempDir(prefix: 'fancad-shx-empty');
      File(p.join(empty.path, 'notes.txt')).writeAsStringSync('not a font');
      final missing = p.join(empty.path, 'gone');

      final scan = await ShxFontCatalog(
        environment: const {},
      ).scan([_root(empty.path), _root(missing)]);

      expect(scan.directories[0].status, ShxDirectoryStatus.empty);
      expect(scan.directories[1].status, ShxDirectoryStatus.missing);
      expect(scan.table.isEmpty, isTrue);
    });

    test('a truncated file is indexed but never parsed into glyphs', () async {
      final dir = tempDir(prefix: 'fancad-shx-truncated');
      File(p.join(dir.path, 'txt.shx')).writeAsBytesSync(Uint8List(0));

      final scan = await ShxFontCatalog(
        environment: const {},
      ).scan([_root(dir.path)]);

      expect(scan.families, ['txt']);
      expect(scan.table.lookup('txt'), isNull);
    });

    test('the parsed face is reused until the file changes', () async {
      final dir = tempDir(prefix: 'fancad-shx-cache');
      final file = File(p.join(dir.path, 'txt.shx'))
        ..writeAsBytesSync(_fontBytes(65, 'A'));
      final catalog = ShxFontCatalog(environment: const {});

      final first = await catalog.scan([_root(dir.path)]);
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
      final second = await catalog.scan([_root(dir.path)]);
      expect(second.table.lookup('txt')?.glyph(66)?.name, 'B');
      expect(second.table.lookup('txt')?.glyph(65), isNull);
    });

    test(
      'an environment path joins the search after the user folder',
      () async {
        final user = tempDir(prefix: 'fancad-shx-user');
        final env = tempDir(prefix: 'fancad-shx-env');
        File(
          p.join(user.path, 'txt.shx'),
        ).writeAsBytesSync(_fontBytes(65, 'A'));
        File(
          p.join(env.path, 'romans.shx'),
        ).writeAsBytesSync(_fontBytes(82, 'R'));

        final catalog = ShxFontCatalog(
          environment: {shxFontsEnvPath: env.path},
        );
        final scan = await catalog.scan([_root(user.path), _root(env.path)]);

        expect(scan.loadedFamilies, 2);
        expect(scan.table.lookup('txt'), isNotNull);
        expect(scan.table.lookup('romans'), isNotNull);
      },
    );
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

  group('ShxFontsNotifier', () {
    ProviderContainer containerFor(Directory root) {
      final store = SettingsStore.inMemory({
        SettingsKeys.shxFontDirectories: [root.path],
        SettingsKeys.detectShxFonts: false,
      });
      return ProviderContainer(
        overrides: [settingsProvider.overrideWithValue(store)],
      );
    }

    test('parallel drawing loads keep same-named SHX faces separate', () async {
      final first = tempDir(prefix: 'fancad-shx-drawing-a');
      final second = tempDir(prefix: 'fancad-shx-drawing-b');
      File(p.join(first.path, 'txt.shx')).writeAsBytesSync(_fontBytes(65, 'A'));
      File(
        p.join(second.path, 'txt.shx'),
      ).writeAsBytesSync(_fontBytes(66, 'B'));
      final container = containerFor(first);
      addTearDown(container.dispose);
      final notifier = container.read(shxFontsNotifierProvider.notifier);
      final front = p.join(first.path, 'first.dwg');
      final back = p.join(second.path, 'second.dwg');
      await Future.wait([
        notifier.loadTableFor(front),
        notifier.loadTableFor(back),
      ]);
      expect(notifier.tableFor(front).lookup('txt')?.glyph(65)?.name, 'A');
      expect(notifier.tableFor(back).lookup('txt')?.glyph(66)?.name, 'B');
      expect(notifier.tableFor(back).lookup('txt')?.glyph(65), isNull);
    });

    test('saving to another drawing folder refreshes its SHX table', () async {
      final source = tempDir(prefix: 'fancad-shx-save-source');
      final destination = tempDir(prefix: 'fancad-shx-save-destination');
      final original = File(p.join(source.path, 'source.dxf'))
        ..writeAsStringSync('0\nSECTION\n2\nENTITIES\n0\nENDSEC\n0\nEOF\n');
      final savedPath = p.join(destination.path, 'saved.dxf');
      File(
        p.join(source.path, 'txt.shx'),
      ).writeAsBytesSync(_fontBytes(65, 'A'));
      File(
        p.join(destination.path, 'txt.shx'),
      ).writeAsBytesSync(_fontBytes(66, 'B'));
      final host = Headless(
        document: false,
        settings: SettingsStore.inMemory({SettingsKeys.detectShxFonts: false}),
      );
      final tab = (await host.workspace.openFile(original.path))!;
      await host.workspace.reloadShxFonts();
      expect(
        host.workspace.shxFontsFor(tab.session).lookup('txt')?.glyph(65),
        isNotNull,
      );
      final refreshed = Completer<void>();
      final listener = host.container.listen(shxFontsNotifierProvider, (
        _,
        status,
      ) {
        if (!status.scanning &&
            status.drawingPath == tab.filePath &&
            p.basename(status.drawingPath ?? '') == 'saved.dxf' &&
            !refreshed.isCompleted) {
          refreshed.complete();
        }
      });
      addTearDown(listener.close);
      expect(await host.workspace.saveTab(tab, savedPath), isNotNull);
      await refreshed.future.timeout(const Duration(seconds: 5));
      final ready = host.workspace.shxFontsFor(tab.session);
      expect(ready.lookup('txt')?.glyph(66)?.name, 'B');
      expect(ready.lookup('txt')?.glyph(65), isNull);
      expect(await host.workspace.loadShxFontsFor(tab.session), same(ready));
    });

    test('an unchanged search path does not bump the revision', () async {
      final root = tempDir(prefix: 'fancad-shx-reload');
      File(p.join(root.path, 'txt.shx')).writeAsBytesSync(_fontBytes(65, 'A'));
      final container = containerFor(root);
      addTearDown(container.dispose);
      final notifier = container.read(shxFontsNotifierProvider.notifier);

      final first = await notifier.reload(
        drawingPath: '',
        requiredMain: const ['txt.shx'],
        requiredBig: const [],
      );
      final second = await notifier.reload(
        drawingPath: '',
        requiredMain: const ['txt.shx'],
        requiredBig: const [],
      );

      expect(first.loadedFamilies, 1);
      expect(second.revision, first.revision);
    });

    test('a face that parses empty is reported missing', () async {
      final root = tempDir(prefix: 'fancad-shx-empty');
      File(p.join(root.path, 'txt.shx')).writeAsBytesSync([1, 2, 3, 4]);
      final container = containerFor(root);
      addTearDown(container.dispose);

      final status = await container
          .read(shxFontsNotifierProvider.notifier)
          .reload(
            drawingPath: '',
            requiredMain: const ['txt.shx'],
            requiredBig: const ['big.shx'],
          );

      // The scan indexes both names, but only a parsed face can draw.
      expect(status.loadedFamilies, 1);
      expect(status.missingMainFonts, ['txt.shx']);
      expect(status.missingBigFonts, ['big.shx']);
    });
  });
}
