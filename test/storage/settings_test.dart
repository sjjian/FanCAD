import 'dart:io';

import 'package:fancad/fancad.dart';
import 'package:fancad_test/fancad_test.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('typed getters fall back when the stored value is the wrong kind', () {
    final store = SettingsStore.inMemory({
      SettingsKeys.showGrid: true,
      SettingsKeys.sidebarWidth: 240,
      SettingsKeys.themeBrightness: 'dark',
      SettingsKeys.recentFiles: ['a.dxf', 3, '  ', '', '  b.dwg  '],
      'blanks': ['', '  '],
      'bad': 'x',
    });
    expect(store.getBool(SettingsKeys.showGrid), isTrue);
    expect(store.getBool('missing', fallback: true), isTrue);
    expect(store.getBool('bad', fallback: true), isTrue);
    expect(store.getDouble(SettingsKeys.sidebarWidth), 240);
    expect(store.getInt(SettingsKeys.sidebarWidth), 240);
    expect(store.getString(SettingsKeys.themeBrightness), 'dark');
    expect(store.getStringList(SettingsKeys.recentFiles), ['a.dxf', 'b.dwg']);
    expect(store.getStringList('blanks'), isEmpty);
    expect(store.getStringList('missing'), isEmpty);
  });

  test('pushRecent keeps the newest path first and drops the tail', () {
    final store = SettingsStore.inMemory();
    store.pushRecent(SettingsKeys.recentFiles, 'a.dxf', limit: 2);
    store.pushRecent(SettingsKeys.recentFiles, 'b.dxf', limit: 2);
    store.pushRecent(SettingsKeys.recentFiles, 'a.dxf', limit: 2);
    expect(store.getStringList(SettingsKeys.recentFiles), ['a.dxf', 'b.dxf']);
    store.pushRecent(SettingsKeys.recentFiles, 'c.dxf', limit: 2);
    expect(store.getStringList(SettingsKeys.recentFiles), ['c.dxf', 'a.dxf']);
    store.set(SettingsKeys.showGrid, true);
    store.set(SettingsKeys.showGrid, true);
    store.set(SettingsKeys.showGrid, null);
    expect(store.values.containsKey(SettingsKeys.showGrid), isFalse);
  });

  test('pushRecent ignores a blank path so it cannot hide real files', () {
    final store = SettingsStore.inMemory({
      SettingsKeys.recentFiles: ['a.dxf'],
    });
    store.pushRecent(SettingsKeys.recentFiles, '   ');
    store.pushRecent(SettingsKeys.recentFiles, '');
    expect(store.getStringList(SettingsKeys.recentFiles), ['a.dxf']);
    store.pushRecent(SettingsKeys.recentFiles, '  b.dxf  ');
    expect(store.getStringList(SettingsKeys.recentFiles), ['b.dxf', 'a.dxf']);
  });

  test('update preferences round-trip through the store', () {
    final store = SettingsStore.inMemory();
    final updates = UpdatesSettings(store);

    final defaults = updates.load();
    expect(defaults.autoCheck, isTrue);
    expect(defaults.promptedVersion, isEmpty);
    expect(defaults.skippedVersion, isEmpty);
    expect(defaults.lastCheckedAt, isNull);

    final checkedAt = DateTime.utc(2026, 10, 30, 9);
    updates.save(
      UpdatesModel(
        autoCheck: false,
        promptedVersion: '0.6.0',
        skippedVersion: '0.5.0',
        lastCheckedAt: checkedAt,
      ),
    );
    final loaded = updates.load();
    expect(loaded.autoCheck, isFalse);
    expect(loaded.promptedVersion, '0.6.0');
    expect(loaded.skippedVersion, '0.5.0');
    expect(loaded.lastCheckedAt, checkedAt);

    updates.save(loaded.copyWith(skippedVersion: ''));
    expect(updates.load().skippedVersion, isEmpty);
  });

  test(
    'a corrupt file is treated as empty and a flush can be reread',
    () async {
      final dir = tempDir(prefix: 'fancad-settings');
      File('${dir.path}/settings.json').writeAsStringSync('{not json');

      final store = await SettingsStore.open(dir.path);
      expect(store.values, isEmpty);
      store.set(SettingsKeys.orthoMode, true);
      await store.flush();

      final reopened = await SettingsStore.open(dir.path);
      expect(reopened.getBool(SettingsKeys.orthoMode), isTrue);
      store.dispose();
      reopened.dispose();
    },
  );

  test(
    'a missing file is treated as empty rather than a failed start',
    () async {
      final dir = tempDir(prefix: 'fancad-settings-missing');
      final store = await SettingsStore.open(dir.path);
      expect(store.values, isEmpty);
      expect(store.getString('missing', fallback: 'dark'), 'dark');
      expect(store.getDouble('missing', fallback: 1.5), 1.5);
      expect(store.getInt('missing', fallback: 7), 7);
      store.dispose();
    },
  );

  test(
    'a JSON array is treated as empty so a non-object file cannot load',
    () async {
      final dir = tempDir(prefix: 'fancad-settings-array');
      File('${dir.path}/settings.json').writeAsStringSync('[1, 2]');

      final store = await SettingsStore.open(dir.path);
      expect(store.values, isEmpty);
      store.dispose();
    },
  );

  test(
    'flush creates a missing support directory so first run can persist',
    () async {
      final parent = tempDir(prefix: 'fancad-settings-first');
      final support = Directory('${parent.path}/nested/support');
      expect(support.existsSync(), isFalse);

      final store = await SettingsStore.open(support.path);
      store.set(SettingsKeys.themeBrightness, 'light');
      await store.flush();

      expect(File('${support.path}/settings.json').existsSync(), isTrue);
      final reopened = await SettingsStore.open(support.path);
      expect(reopened.getString(SettingsKeys.themeBrightness), 'light');
      store.dispose();
      reopened.dispose();
    },
  );

  test('an in-memory store does not arm a disk flush timer', () {
    final store = SettingsStore.inMemory();
    store.set(SettingsKeys.themeBrightness, 'light');
    expect(store.getString(SettingsKeys.themeBrightness), 'light');
    store.dispose();
  });

  test('the active font folder round-trips with the known list', () {
    final store = SettingsStore.inMemory();
    final fonts = FontsSettings(store);

    final defaults = fonts.load();
    expect(defaults.activeDirectory, isNull);
    expect(defaults.discoveredDirectories, isEmpty);
    expect(defaults.initialDiscoveryDone, isFalse);

    fonts.save(
      const FontsModel(
        activeDirectory: '/opt/cad/fonts',
        discoveredDirectories: ['/opt/cad/fonts', '/home/me/fonts'],
        initialDiscoveryDone: true,
      ),
    );

    expect(store.getString(SettingsKeys.shxActiveDirectory), '/opt/cad/fonts');
    expect(store.getStringList(SettingsKeys.shxDiscoveredDirectories), [
      '/opt/cad/fonts',
      '/home/me/fonts',
    ]);
    expect(store.getBool(SettingsKeys.shxInitialDiscoveryDone), isTrue);

    final reloaded = fonts.load();
    expect(reloaded.activeDirectory, '/opt/cad/fonts');
    expect(reloaded.discoveredDirectories, [
      '/opt/cad/fonts',
      '/home/me/fonts',
    ]);
    expect(reloaded.initialDiscoveryDone, isTrue);
  });
}
