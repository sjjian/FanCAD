import 'dart:async';
import 'dart:io';

import 'package:fancad/fancad.dart';
import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/workbench.dart';
import '../../support/workspace.dart';

bool _hasActiveInput(ProviderContainer container) {
  final workspace = container.read(workspaceNotifierProvider.notifier);
  final id = workspace.state.activeSessionId;
  return id != null && workspace.commandRuns.sessionIfAny(id)?.current != null;
}

Tooltip _scopeTooltip(WidgetTester tester) => tester.widget<Tooltip>(
  find.descendant(
    of: find.byKey(const Key('export-scope')),
    matching: find.byType(Tooltip),
  ),
);

/// Opens the canvas context menu from a stable empty spot; the menu itself is
/// built from the selection, not from what is under the cursor.
Future<void> _openCanvasContextMenu(WidgetTester tester) async {
  final canvas = tester.getRect(find.byType(CadCanvas));
  final viewport = tester.getRect(find.byKey(const Key('canvas-hud')));
  final location = Offset(viewport.left + 40, canvas.top + 72);
  final pointer = TestPointer(
    1,
    PointerDeviceKind.mouse,
    null,
    kSecondaryMouseButton,
  );
  await tester.sendEventToBinding(pointer.hover(location));
  await tester.sendEventToBinding(pointer.down(location));
  await tester.sendEventToBinding(pointer.up());
  await tester.pump();
  await tester.pump();
}

/// Workbench layout tests.
///
/// These check the wiring rather than the geometry: that the workbench mounts,
/// that a command run from the command hub reaches the document, and that the
/// registry the command list shows is the same one an AI turn would call. The
/// geometry itself is covered by the package tests.
void main() {
  testWidgets('opening a file leaves the start page while it loads', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('fancad-open-progress');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/part.dxf')..createSync();
    final gate = Completer<void>();
    final container = await pumpWorkbench(tester);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    workspace.drawingFiles = _PausedDrawingFiles(gate);

    final pending = workspace.openFile(file.path);
    await tester.pump();

    expect(find.byKey(const Key('opening-canvas')), findsOneWidget);
    expect(find.text('Opening'), findsOneWidget);
    expect(find.text('part.dxf'), findsWidgets);
    expect(find.byKey(const Key('empty-workspace-new')), findsNothing);

    gate.complete();
    await pending;
    await tester.pump();
    expect(find.byKey(const Key('opening-canvas')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'a failed open explains itself and closes back to the start page',
    (tester) async {
      final container = await pumpWorkbench(tester);
      final workspace = container.read(workspaceNotifierProvider.notifier);

      expect(
        await workspace.openFile('/tmp/fancad-widget-missing.dxf'),
        isNull,
      );
      await tester.pump();

      expect(find.byKey(const Key('open-failed-card')), findsOneWidget);
      expect(find.textContaining('fancad-widget-missing.dxf'), findsWidgets);
      expect(find.byKey(const Key('empty-workspace-new')), findsNothing);

      await tester.tap(find.byKey(const Key('open-failed-close')));
      await tester.pump();

      expect(find.byKey(const Key('open-failed-card')), findsNothing);
      expect(find.byKey(const Key('empty-workspace-new')), findsOneWidget);
      expect(workspace.active!.isStartPage, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('the workbench mounts and shows the empty state', (tester) async {
    await pumpWorkbench(tester);

    expect(find.text('FanCAD'), findsWidgets);
    expect(find.byKey(const Key('empty-workspace-new')), findsOneWidget);
    expect(find.byKey(const Key('empty-workspace-open')), findsOneWidget);
    expect(find.byKey(const Key('empty-workspace-recent')), findsOneWidget);
    expect(find.byKey(const Key('empty-workspace-github')), findsOneWidget);
    expect(find.text('New drawing'), findsNothing);
    expect(find.text('Layers'), findsOneWidget);
    expect(find.text('Layouts'), findsNothing);
    // Sidebar show/hide lives on the activity bar; a title-bar hamburger
    // was the same action twice.
    expect(find.byIcon(Icons.menu), findsOneWidget);
    expect(find.byIcon(Icons.view_sidebar_outlined), findsNothing);
    expect(find.text('ASSISTANT'), findsNothing);
    expect(find.byIcon(Icons.auto_awesome_outlined), findsOneWidget);
    expect(find.byIcon(Icons.settings_outlined), findsOneWidget);
    expect(find.byKey(const Key('activity-preferences')), findsOneWidget);
    expect(find.byKey(const Key('activity-extensions')), findsOneWidget);
    expect(find.byKey(const Key('activity-editor')), findsNothing);
  });

  testWidgets('the command list omits hidden command groups', (tester) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);

    workspace.revealPanel('commands');
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('commands-filter')), findsOneWidget);
    expect(find.byKey(const Key('commands-command-query.area')), findsNothing);
    expect(find.byKey(const Key('commands-command-layout.list')), findsNothing);
    expect(
      find.byKey(const Key('commands-command-edit.stretch')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('commands-command-print.export')),
      findsNothing,
    );
  });

  testWidgets('the start page magnifier searches every recent file', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('fancad-recent-palette');
    addTearDown(() => dir.deleteSync(recursive: true));
    final alpha = File('${dir.path}/alpha.dxf')..createSync();
    final beta = File('${dir.path}/beta.dxf')..createSync();
    await pumpWorkbench(
      tester,
      settings: SettingsStore.inMemory({
        SettingsKeys.recentFiles: [alpha.path, beta.path],
      }),
    );

    await tester.tap(find.byKey(const Key('empty-workspace-recent')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('recent-palette-search')), findsOneWidget);
    expect(
      find.byKey(ValueKey('recent-palette-${alpha.path}')),
      findsOneWidget,
    );
    expect(find.byKey(ValueKey('recent-palette-${beta.path}')), findsOneWidget);
    expect(
      find.byKey(ValueKey('recent-palette-reveal-${alpha.path}')),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const Key('recent-palette-search')),
      'beta',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('recent-palette-${alpha.path}')), findsNothing);
    expect(find.byKey(ValueKey('recent-palette-${beta.path}')), findsOneWidget);

    await tester.tap(find.byKey(ValueKey('recent-palette-${beta.path}')));
    await tester.pump();
    expect(find.byKey(const Key('recent-palette-search')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a long recent filename stays inside the start page row', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('fancad-recent-row');
    addTearDown(() => dir.deleteSync(recursive: true));
    final name = '${'very-long-drawing-name-' * 4}.dwg';
    final file = File('${dir.path}/$name')..createSync();
    await pumpWorkbench(
      tester,
      settings: SettingsStore.inMemory({
        SettingsKeys.recentFiles: [file.path],
      }),
    );

    expect(tester.takeException(), isNull);
    final label = find.byType(FileName);
    expect(label, findsOneWidget);
    expect(tester.widget<FileName>(label).name, name);
    final shown = tester.widget<Text>(
      find.descendant(of: label, matching: find.byType(Text)),
    );
    expect(shown.data, isNot(name));
    expect(shown.data, endsWith('.dwg'));
    final rowFinder = find.ancestor(
      of: label,
      matching: find.byType(FanCadRow),
    );
    final reveal = tester.getRect(
      find.descendant(of: rowFinder, matching: find.byType(FanCadIconButton)),
    );
    final row = tester.getRect(rowFinder);
    expect(reveal.right, moreOrLessEquals(row.right, epsilon: 1));
  });

  testWidgets('a cold start lands on the start screen, not Drawing1', (
    tester,
  ) async {
    final container = await pumpFanCadApp(tester);

    expect(find.byKey(const Key('empty-workspace-new')), findsOneWidget);
    expect(find.byKey(const Key('empty-workspace-github')), findsOneWidget);
    expect(find.text('New drawing'), findsNothing);
    expect(find.text('Drawing1'), findsNothing);
    expect(find.text('This drawing is empty'), findsNothing);
    expect(container.read(workspaceNotifierProvider.notifier).tabs, isEmpty);
  });

  testWidgets(
    'the tab plus control opens the start screen, not a new drawing',
    (tester) async {
      final container = await pumpWorkbench(tester, document: true);
      expect(find.text('Drawing1'), findsOneWidget);
      expect(find.byKey(const Key('empty-workspace-new')), findsNothing);

      await tester.tap(find.byKey(const Key('document-new-tab')));
      await tester.pump();
      expect(find.text('Start'), findsOneWidget);
      expect(find.byKey(const Key('empty-workspace-new')), findsOneWidget);
      expect(find.text('Drawing1'), findsOneWidget);
      expect(
        container.read(workspaceNotifierProvider.notifier).tabs,
        hasLength(2),
      );
      expect(
        container.read(workspaceNotifierProvider.notifier).active!.isStartPage,
        isTrue,
      );

      await tester.tap(find.byKey(const Key('empty-workspace-new')));
      await tester.pump();
      expect(find.byKey(const Key('empty-workspace-new')), findsNothing);
      expect(
        container.read(workspaceNotifierProvider.notifier).tabs,
        hasLength(2),
      );
      expect(
        container.read(workspaceNotifierProvider.notifier).active!.isStartPage,
        isFalse,
      );
      expect(
        container.read(workspaceNotifierProvider.notifier).hasDocument,
        isTrue,
      );
    },
  );

  testWidgets('switching to Simplified Chinese localizes chrome', (
    tester,
  ) async {
    await pumpWorkbench(tester);

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('settings-dialog')), findsOneWidget);

    await tester.tap(find.byKey(const Key('settings-language')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings-language-zh')));
    await tester.pumpAndSettle();

    expect(find.text('设置'), findsWidgets);
    expect(find.byKey(const Key('empty-workspace-new')), findsOneWidget);
    expect(find.text('LAYERS'), findsNothing);
    await tester.tap(find.byKey(const Key('settings-close')));
    await tester.pumpAndSettle();
    expect(find.text('图层'), findsOneWidget);
  });

  testWidgets('the settings dialog writes the assistant model', (tester) async {
    final container = await pumpWorkbench(tester);

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('settings-dialog')), findsOneWidget);

    await tester.tap(find.byKey(const Key('settings-tab-models')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('settings-profile-edit-default')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const Key('settings-model-field')),
      'deepseek-chat',
    );
    await tester.pump();
    expect(
      container.read(settingsProvider).getString(SettingsKeys.aiModel),
      isNot('deepseek-chat'),
    );

    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();

    expect(
      container.read(settingsProvider).getString(SettingsKeys.aiModel),
      'deepseek-chat',
    );
  });

  testWidgets('assistant open settings lands on the assistant page', (
    tester,
  ) async {
    await pumpWorkbench(tester);

    await tester.tap(find.byIcon(Icons.auto_awesome_outlined));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const Key('assistant-open-settings')));
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const Key('settings-dialog')), findsOneWidget);
    expect(find.byKey(const Key('settings-current-model')), findsOneWidget);
    expect(find.byKey(const Key('settings-add-profile')), findsNothing);
  });

  testWidgets('empty-state open settings lands on the models page', (
    tester,
  ) async {
    await pumpWorkbench(tester);

    await tester.tap(find.byIcon(Icons.auto_awesome_outlined));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Open settings'));
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const Key('settings-dialog')), findsOneWidget);
    expect(find.byKey(const Key('settings-add-profile')), findsOneWidget);
    expect(find.byKey(const Key('settings-profile-default')), findsOneWidget);
  });

  testWidgets('the assistant opens on the right without replacing Layers', (
    tester,
  ) async {
    await pumpWorkbench(tester);

    await tester.tap(find.byIcon(Icons.auto_awesome_outlined));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Layers'), findsOneWidget);
    expect(find.byKey(const Key('assistant-session-tabs')), findsOneWidget);
    expect(find.text('ASSISTANT'), findsNothing);
  });

  testWidgets('revealPanel(ai) opens the right dock, not the left sidebar', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester);

    container.read(workspaceNotifierProvider.notifier).revealPanel('ai');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Layers'), findsOneWidget);
    expect(find.byKey(const Key('assistant-session-tabs')), findsOneWidget);
    expect(find.text('ASSISTANT'), findsNothing);
  });

  testWidgets('selecting an object switches the left sidebar to Properties', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    expect(container.read(layoutNotifierProvider).sidebarView, 'layers');
    expect(find.text('Layers'), findsOneWidget);

    final tab = container.read(workspaceNotifierProvider.notifier).active!;
    final line = tab.document.addEntity(
      const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(4, 0)),
    );
    tab.session.selection.replace([line.id]);
    await tester.pump();

    expect(container.read(layoutNotifierProvider).sidebarView, 'properties');
    expect(find.text('Properties'), findsOneWidget);
    expect(find.text('Layers'), findsNothing);
  });

  testWidgets('a right-click opens the menu without another pointer move', (
    tester,
  ) async {
    await pumpWorkbench(tester, document: true);
    await tester.pumpAndSettle();

    final canvas = tester.getRect(find.byType(CadCanvas));
    final viewport = tester.getRect(find.byKey(const Key('canvas-hud')));
    final location = Offset(viewport.left + 40, canvas.top + 72);
    final pointer = TestPointer(
      1,
      PointerDeviceKind.mouse,
      null,
      kSecondaryMouseButton,
    );
    await tester.sendEventToBinding(pointer.hover(location));
    await tester.pumpAndSettle();
    await tester.sendEventToBinding(pointer.down(location));
    await tester.pumpAndSettle();
    await tester.sendEventToBinding(pointer.up());
    await tester.pump();

    expect(find.byKey(const Key('canvas-export')), findsOneWidget);
  });

  testWidgets('a right-click on a selection adds it to the assistant', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;
    final line = tab.document.addEntity(
      const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(4, 0)),
    );
    tab.session.selection.replace([line.id]);
    await tester.pump();

    final canvas = tester.getRect(find.byType(CadCanvas));
    final viewport = tester.getRect(find.byKey(const Key('canvas-hud')));
    final location = Offset(viewport.left + 40, canvas.top + 72);
    final pointer = TestPointer(
      1,
      PointerDeviceKind.mouse,
      null,
      kSecondaryMouseButton,
    );
    await tester.sendEventToBinding(pointer.hover(location));
    await tester.sendEventToBinding(pointer.down(location));
    await tester.sendEventToBinding(pointer.up());
    await tester.pump();
    await tester.pump();

    final addToChat = find.byKey(const Key('canvas-add-to-chat'));
    expect(addToChat, findsOneWidget);
    final menu = tester.getRect(
      find.ancestor(of: addToChat, matching: find.byType(Material)).first,
    );
    expect(menu.left, closeTo(location.dx, 1));
    expect(menu.top, closeTo(location.dy, 1));
    await tester.tap(addToChat);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(container.read(assistantNotifierProvider).pins, isNotEmpty);
    expect(find.byKey(const Key('assistant-session-tabs')), findsOneWidget);
    expect(find.byKey(const Key('assistant-pin-0')), findsOneWidget);
  });

  testWidgets('a locked selection locks the destructive context-menu items', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;
    tab.document.putLayer(const LayerDef(name: 'LOCK', locked: true));
    final line = tab.document.addEntity(
      const LineEntity(
        id: 0,
        props: EntityProps(layer: 'LOCK'),
        start: Vec2.zero(),
        end: Vec2(4, 0),
      ),
    );
    tab.session.selection.replace([line.id]);
    await tester.pump();

    await _openCanvasContextMenu(tester);

    expect(find.byKey(const Key('canvas-edit-object')), findsNothing);

    for (final key in const [
      'canvas-erase',
      'canvas-move',
      'canvas-cut',
      'canvas-hide',
    ]) {
      final item = tester.widget<PopupMenuItem<String>>(find.byKey(Key(key)));
      expect(item.enabled, isFalse, reason: key);
      expect(
        find.descendant(
          of: find.byKey(Key(key)),
          matching: find.byIcon(Icons.lock_outline),
        ),
        findsOneWidget,
        reason: key,
      );
    }
    final copy = tester.widget<PopupMenuItem<String>>(
      find.byKey(const Key('canvas-copy')),
    );
    expect(copy.enabled, isTrue);
    expect(
      find.descendant(
        of: find.byKey(const Key('canvas-copy')),
        matching: find.byIcon(Icons.lock_outline),
      ),
      findsNothing,
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
  });

  testWidgets('a right-click on text offers edit and drops properties', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;
    final text = tab.document.addEntity(
      const TextEntity(id: 0, position: Vec2.zero(), content: 'NOTE'),
    );
    tab.session.selection.replace([text.id]);
    await tester.pump();

    await _openCanvasContextMenu(tester);

    final edit = find.byKey(const Key('canvas-edit-object'));
    expect(edit, findsOneWidget);
    expect(
      find.descendant(of: edit, matching: find.text('Edit Text')),
      findsOneWidget,
    );
    final values = tester
        .widgetList<PopupMenuItem<String>>(find.byType(PopupMenuItem<String>))
        .map((item) => item.value);
    expect(values, isNot(contains('__properties__')));

    await tester.tap(edit);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('text-edit-field')), findsOneWidget);
  });

  testWidgets('a right-click on an insert offers attribute edit', (
    tester,
  ) async {
    final container = await pumpWorkbench(
      tester,
      document: true,
      prepare: (container) {
        final document = container
            .read(workspaceNotifierProvider.notifier)
            .active!
            .document;
        document.addEntity(
          const AttdefEntity(
            id: 0,
            position: Vec2.zero(),
            tag: 'DWGNO',
            prompt: 'Drawing number',
            defaultValue: 'JS.001',
          ),
          blockName: 'WIDGET',
        );
        document.addEntity(
          const InsertEntity(
            id: 0,
            blockName: 'WIDGET',
            position: Vec2(20, 0),
            attributes: {'DWGNO': 'JS.014'},
          ),
        );
      },
    );
    final tab = container.read(workspaceNotifierProvider.notifier).active!;
    final insert = tab.document.entities.whereType<InsertEntity>().single;
    tab.session.selection.replace([insert.id]);
    await tester.pump();

    await _openCanvasContextMenu(tester);

    final edit = find.byKey(const Key('canvas-edit-object'));
    expect(
      find.descendant(of: edit, matching: find.text('Edit Attributes')),
      findsOneWidget,
    );

    await tester.tap(edit);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('attribute-edit-DWGNO')), findsOneWidget);
  });

  testWidgets('a right-click on a hatch offers pattern edit', (tester) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;
    final hatch = tab.document.addEntity(
      const HatchEntity(id: 0, loops: [], patternName: 'ANSI31', solid: false),
    );
    tab.session.selection.replace([hatch.id]);
    await tester.pump();

    await _openCanvasContextMenu(tester);

    final edit = find.byKey(const Key('canvas-edit-object'));
    expect(
      find.descendant(of: edit, matching: find.text('Hatch Edit')),
      findsOneWidget,
    );

    await tester.tap(edit);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('hatch-editor-card')), findsOneWidget);
    expect(find.byKey(const Key('hatch-scale')), findsOneWidget);
  });

  testWidgets('a right-click on locked text disables edit', (tester) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;
    tab.document.putLayer(const LayerDef(name: 'LOCK', locked: true));
    final text = tab.document.addEntity(
      const TextEntity(
        id: 0,
        props: EntityProps(layer: 'LOCK'),
        position: Vec2.zero(),
        content: 'NOTE',
      ),
    );
    tab.session.selection.replace([text.id]);
    await tester.pump();

    await _openCanvasContextMenu(tester);

    final edit = find.byKey(const Key('canvas-edit-object'));
    final item = tester.widget<PopupMenuItem<String>>(edit);
    expect(item.enabled, isFalse);
    expect(
      find.descendant(of: edit, matching: find.byIcon(Icons.lock_outline)),
      findsOneWidget,
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
  });

  testWidgets('a right-click on export opens the pane', (tester) async {
    await pumpWorkbench(tester, document: true);
    final canvas = tester.getRect(find.byType(CadCanvas));
    final viewport = tester.getRect(find.byKey(const Key('canvas-hud')));
    final location = Offset(viewport.left + 40, canvas.top + 72);
    final pointer = TestPointer(
      1,
      PointerDeviceKind.mouse,
      null,
      kSecondaryMouseButton,
    );
    await tester.sendEventToBinding(pointer.hover(location));
    await tester.sendEventToBinding(pointer.down(location));
    await tester.sendEventToBinding(pointer.up());
    await tester.pump();
    await tester.pump();

    final export = find.byKey(const Key('canvas-export'));
    expect(export, findsOneWidget);
    final exportRect = tester.getRect(export);
    final undo = tester.getRect(find.text('Undo'));
    expect(exportRect.bottom, lessThanOrEqualTo(undo.top));
    expect(
      tester.getRect(find.text('Export')).left,
      closeTo(tester.getRect(find.text('Select all')).left, 1),
    );
    expect(find.byKey(const Key('canvas-export-svg')), findsNothing);

    await tester.tap(export);
    await tester.pump();
    await tester.pump();
    expect(export, findsNothing);
    expect(find.byKey(const Key('export-panel')), findsOneWidget);
    expect(find.text('SVG, Full drawing'), findsOneWidget);
  });

  testWidgets('export opens the left pane and a canvas status', (tester) async {
    await pumpWorkbench(tester, document: true);
    final canvas = tester.getRect(find.byType(CadCanvas));
    final viewport = tester.getRect(find.byKey(const Key('canvas-hud')));
    final location = Offset(viewport.left + 40, canvas.top + 72);
    final pointer = TestPointer(
      1,
      PointerDeviceKind.mouse,
      null,
      kSecondaryMouseButton,
    );
    await tester.sendEventToBinding(pointer.hover(location));
    await tester.sendEventToBinding(pointer.down(location));
    await tester.sendEventToBinding(pointer.up());
    await tester.pump();
    await tester.pump();

    await tester.tap(find.byKey(const Key('canvas-export')));
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const Key('export-panel')), findsOneWidget);
    expect(find.byKey(const Key('canvas-export-status')), findsOneWidget);
    expect(find.text('SVG, Full drawing'), findsOneWidget);
    expect(find.text('Export SVG'), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const Key('canvas-export-status')),
        matching: find.byKey(const Key('export-commit')),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('export-scope')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const Key('export-scope-extents')), findsOneWidget);
    expect(
      tester
          .getRect(
            find.descendant(
              of: find.byKey(const Key('export-scope-extents')),
              matching: find.text('Full drawing'),
            ),
          )
          .left,
      closeTo(
        tester
            .getRect(
              find.descendant(
                of: find.byKey(const Key('export-scope')),
                matching: find.text('Full drawing'),
              ),
            )
            .left,
        1,
      ),
    );
    expect(find.byKey(const Key('export-scope-view')), findsOneWidget);
    expect(find.byKey(const Key('export-scope-window')), findsOneWidget);
    expect(find.byKey(const Key('export-scope-selection')), findsNothing);

    await tester.tap(find.byKey(const Key('export-scope-view')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('SVG, Visible window'), findsOneWidget);
    expect(_scopeTooltip(tester).message, contains(','));

    await tester.tap(find.byKey(const Key('export-scope')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byKey(const Key('export-scope-window')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('SVG, Region'), findsOneWidget);
    expect(
      _scopeTooltip(tester).message,
      'Drag on the drawing to mark the region.',
    );

    final drawing = tester.getRect(find.byType(CadCanvas));
    final gesture = await tester.startGesture(
      drawing.center,
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveBy(const Offset(90, 60));
    await gesture.up();
    await tester.pump();
    expect(
      _scopeTooltip(tester).message,
      isNot('Drag on the drawing to mark the region.'),
    );
    expect(_scopeTooltip(tester).message, contains(','));

    expect(find.byKey(const Key('export-layer-0')), findsNothing);
    expect(find.text('Edit layers'), findsNothing);
    final count = tester.getRect(find.byKey(const Key('export-layer-count')));
    expect(count.left, closeTo(tester.getRect(find.text('SVG')).left, 1));
    expect(
      tester.getRect(find.byKey(const Key('export-edit-layers'))).right,
      closeTo(tester.getRect(find.byKey(const Key('export-format'))).right, 1),
    );
    final marked = _scopeTooltip(tester).message;
    await tester.tap(find.byKey(const Key('export-edit-layers')));
    await tester.pump();
    expect(find.byKey(const Key('export-panel')), findsNothing);
    expect(find.text('Filter layers'), findsOneWidget);

    await tester.tap(find.byKey(const Key('activity-export')));
    await tester.pump();
    expect(find.byKey(const Key('export-panel')), findsOneWidget);
    expect(_scopeTooltip(tester).message, marked);
    expect(marked, isNot('Drag on the drawing to mark the region.'));

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.byKey(const Key('export-panel')), findsOneWidget);
    expect(find.byKey(const Key('canvas-export-status')), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('canvas-export-status')),
        matching: find.text('Cancel'),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('export-panel')), findsNothing);
    expect(find.byKey(const Key('canvas-export-status')), findsNothing);
  });

  testWidgets('the activity bar switches to export and back', (tester) async {
    await pumpWorkbench(tester, document: true);

    await tester.tap(find.byKey(const Key('activity-export')));
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const Key('export-panel')), findsOneWidget);
    expect(find.byKey(const Key('canvas-export-status')), findsOneWidget);
    expect(find.text('SVG, Full drawing'), findsOneWidget);

    await tester.tap(find.byKey(const Key('activity-layers')));
    await tester.pump();

    expect(find.byKey(const Key('export-panel')), findsNothing);
    expect(find.byKey(const Key('canvas-export-status')), findsNothing);
    expect(find.text('Layers'), findsOneWidget);
  });

  testWidgets('each drawing keeps its own export choices', (tester) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);

    await tester.tap(find.byKey(const Key('activity-export')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('export-format')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byKey(const Key('export-format-pdf')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byKey(const Key('export-scope')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byKey(const Key('export-scope-view')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('PDF, Visible window'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('canvas-export-status')),
        matching: find.text('Cancel'),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('activity-export')));
    await tester.pump();
    expect(find.text('PDF, Visible window'), findsOneWidget);

    await workspace.run('file.new');
    await tester.pump();
    expect(find.byKey(const Key('export-panel')), findsNothing);

    await tester.tap(find.byKey(const Key('activity-export')));
    await tester.pump();
    expect(find.text('SVG, Full drawing'), findsOneWidget);

    final sessions = container.read(workspaceNotifierProvider).sessions;
    await tester.tap(find.byKey(Key('document-tab-${sessions.first.id}')));
    await tester.pump();
    expect(find.text('PDF, Visible window'), findsOneWidget);

    await tester.tap(find.byKey(Key('document-tab-${sessions.last.id}')));
    await tester.pump();
    expect(find.text('SVG, Full drawing'), findsOneWidget);
  });

  testWidgets('an assistant turn banners the canvas as read-only', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    expect(find.byKey(const Key('canvas-assistant-busy')), findsNothing);
    final canvasBefore = tester.getRect(find.byType(CadCanvas));

    container.read(workspaceNotifierProvider.notifier).setAssistantBusy(true);
    await tester.pump();

    expect(tester.getRect(find.byType(CadCanvas)), canvasBefore);
    expect(find.byKey(const Key('canvas-assistant-busy')), findsOneWidget);
    expect(
      find.text('The assistant is working. The drawing cannot be edited.'),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('canvas-assistant-busy')),
        matching: find.text('Stop'),
      ),
      findsOneWidget,
    );

    container.read(workspaceNotifierProvider.notifier).setAssistantBusy(false);
    await tester.pump();
    expect(find.byKey(const Key('canvas-assistant-busy')), findsNothing);
  });

  testWidgets('viewport chrome is centered on the drawing, not the canvas', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);

    expect(find.byKey(const Key('canvas-empty-hint')), findsOneWidget);
    _expectViewportCenter(
      tester,
      const Key('canvas-empty-hint'),
      vertical: true,
    );

    final pending = workspace.run('draw.circle');
    await tester.pump();
    expect(find.byKey(const Key('canvas-prompt-hud')), findsOneWidget);
    expect(find.byKey(const Key('canvas-empty-hint')), findsNothing);
    _expectViewportCenter(tester, const Key('canvas-prompt-hud'));

    workspace.cancelActive();
    await pending;
    await tester.pump();

    workspace.setAssistantBusy(true);
    await tester.pump();
    _expectViewportCenter(tester, const Key('canvas-assistant-busy'));
  });

  testWidgets('switching layout selects that row on the next frame', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    await tester.tap(find.byKey(const Key('activity-layouts')));
    await tester.pump();

    final created = await workspace.run(
      'layout.new',
      args: {'name': 'Layout1'},
    );
    expect(created.isOk, isTrue);
    await tester.pump();
    expect(
      tester
          .widget<FanCadTab>(find.byKey(const Key('layout-tab-Layout1')))
          .selected,
      isTrue,
    );

    await tester.tap(find.byKey(const Key('layout-tab-Model')));
    await tester.pump();
    expect(
      tester
          .widget<FanCadTab>(find.byKey(const Key('layout-tab-Model')))
          .selected,
      isTrue,
    );
    expect(
      tester
          .widget<FanCadTab>(find.byKey(const Key('layout-tab-Layout1')))
          .selected,
      isFalse,
    );
  });

  testWidgets('a paper-space double-click never maximizes the viewport', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;
    expect(
      (await workspace.run('layout.new', args: {'name': 'Layout1'})).isOk,
      isTrue,
    );
    final viewport = await workspace.run(
      'layout.mview',
      args: {
        'corner1': [20, 20],
        'corner2': [250, 180],
      },
    );
    expect(viewport.isOk, isTrue, reason: viewport.message);
    await tester.pumpAndSettle();

    final canvas = tester.getRect(find.byType(CadCanvas));
    final screen = tab.viewport.viewport.toScreen(const Vec2(100, 100));
    final point = Offset(canvas.left + screen.dx, canvas.top + screen.dy);
    await tester.tapAt(point);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(point);
    await tester.pumpAndSettle();

    expect(tab.maximizedLayoutName, isNull);
    expect(
      runningCommandOf(container.read(workspaceNotifierProvider.notifier)),
      isNull,
    );
  });

  testWidgets('a block without attributes explains the empty window', (
    tester,
  ) async {
    final container = await pumpWorkbench(
      tester,
      document: true,
      prepare: (container) {
        final document = container
            .read(workspaceNotifierProvider.notifier)
            .active!
            .document;
        document.addEntity(
          const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(10, 0)),
          blockName: 'WIDGET',
        );
        document.addEntity(
          const InsertEntity(id: 0, blockName: 'WIDGET', position: Vec2.zero()),
        );
      },
    );
    final tab = container.read(workspaceNotifierProvider.notifier).active!;
    await tester.pump();

    final canvas = tester.getRect(find.byType(CadCanvas));
    final screen = tab.viewport.viewport.toScreen(const Vec2(5, 0));
    final point = Offset(canvas.left + screen.dx, canvas.top + screen.dy);
    await tester.tapAt(point);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(point);
    await tester.pumpAndSettle();

    final card = find.byKey(const Key('attribute-editor-card'));
    expect(card, findsOneWidget);
    expect(find.byKey(const Key('block-no-attributes')), findsOneWidget);
    expect(find.text('No editable attributes'), findsOneWidget);
    expect(find.byKey(const Key('attribute-edit-save')), findsNothing);
    expect(find.byKey(const Key('attribute-edit-block')), findsOneWidget);

    await tester.tap(find.byKey(const Key('attribute-edit-cancel')));
    await tester.pumpAndSettle();
    expect(card, findsNothing);
  });

  testWidgets('a hidden layer uses the same floating canvas notice', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    expect(find.byKey(const Key('canvas-layers-off')), findsNothing);
    final canvasBefore = tester.getRect(find.byType(CadCanvas));

    container.read(workspaceNotifierProvider.notifier).active!.session.edit(
      'Hide',
      (tx) {
        tx.putLayer(const LayerDef(name: '0', visible: false));
      },
    );
    await tester.pump();

    expect(tester.getRect(find.byType(CadCanvas)), canvasBefore);
    expect(find.byKey(const Key('canvas-layers-off')), findsOneWidget);
    expect(find.text('1 layer is off'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('canvas-layers-off')),
        matching: find.text('Show all layers'),
      ),
      findsOneWidget,
    );
    expect(find.byType(FanCadBanner), findsNothing);
  });

  testWidgets('a locked layer warns only for the selected objects', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;
    tab.document.putLayer(const LayerDef(name: '0', locked: true));
    final line = tab.document.addEntity(
      const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(10, 0)),
    );
    await tester.pump();

    expect(find.byKey(const Key('canvas-layer-locked')), findsNothing);
    expect(
      find.byKey(const Key('canvas-selection-layer-locked')),
      findsNothing,
    );

    tab.session.selection.replace([line.id]);
    await tester.pump();

    expect(
      find.byKey(const Key('canvas-selection-layer-locked')),
      findsOneWidget,
    );
    expect(find.text('Object layer "0" is locked'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('canvas-selection-layer-locked')),
        matching: find.text('Unlock'),
      ),
    );
    await tester.pumpAndSettle();

    expect(tab.document.layer('0')!.locked, isFalse);
    expect(
      find.byKey(const Key('canvas-selection-layer-locked')),
      findsNothing,
    );
    expect(tab.selection.ids, {line.id});
  });

  testWidgets('several locked layers are named and outrank view notices', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;
    for (final name in const ['LOCK-A', 'LOCK-B', 'LOCK-C']) {
      tab.document.putLayer(LayerDef(name: name, locked: true));
    }
    final first = tab.document.addEntity(
      const LineEntity(
        id: 0,
        props: EntityProps(layer: 'LOCK-A'),
        start: Vec2.zero(),
        end: Vec2(4, 0),
      ),
    );
    final second = tab.document.addEntity(
      const LineEntity(
        id: 0,
        props: EntityProps(layer: 'LOCK-B'),
        start: Vec2(0, 1),
        end: Vec2(4, 1),
      ),
    );
    final third = tab.document.addEntity(
      const LineEntity(
        id: 0,
        props: EntityProps(layer: 'LOCK-C'),
        start: Vec2(0, 2),
        end: Vec2(4, 2),
      ),
    );
    tab.session.selection.replace([first.id, second.id]);
    await tester.pump();

    expect(
      find.text('Object layers "LOCK-A" and "LOCK-B" are locked'),
      findsOneWidget,
    );

    tab.session.selection.replace([first.id, second.id, third.id]);
    await tester.pump();

    expect(
      find.text('Selected objects are on 3 locked layers, including "LOCK-A"'),
      findsOneWidget,
    );

    tab.session.edit('Hide', (tx) {
      tx.putLayer(const LayerDef(name: 'OFF', visible: false));
    });
    await tester.pump();

    expect(
      find.byKey(const Key('canvas-selection-layer-locked')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('canvas-layers-off')), findsNothing);
  });

  testWidgets('an assistant turn ignores a grip drag on the canvas', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;
    final line = tab.document.addEntity(
      const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(10, 0)),
    );
    tab.session.selection.replace([line.id]);
    container.read(workspaceNotifierProvider.notifier).setAssistantBusy(true);
    await tester.pump();

    final canvas = tester.getRect(find.byType(CadCanvas));
    final origin = Offset(
      canvas.left + tab.viewport.viewport.toScreen(Vec2.zero()).dx,
      canvas.top + tab.viewport.viewport.toScreen(Vec2.zero()).dy,
    );
    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(pointer.hover(origin));
    await tester.sendEventToBinding(pointer.down(origin));
    await tester.sendEventToBinding(
      pointer.move(origin + const Offset(40, 30)),
    );
    await tester.sendEventToBinding(pointer.up());
    await tester.pump();

    final after = tab.document.entity(line.id)! as LineEntity;
    expect(after.start, const Vec2.zero());
    expect(after.end, const Vec2(10, 0));
  });

  testWidgets('layout chips sit in the left sidebar, not under the canvas', (
    tester,
  ) async {
    await pumpWorkbench(tester, document: true);

    expect(find.text('Model'), findsNothing);
    expect(find.text('Layouts'), findsNothing);
    expect(find.text('FanCAD'), findsNothing);
    expect(find.byKey(const Key('status-bar')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('canvas-hud')),
        matching: find.text('Model'),
      ),
      findsNothing,
    );

    await tester.tap(find.byKey(const Key('activity-layouts')));
    await tester.pump();
    expect(find.text('Layouts'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('layouts-panel')),
        matching: find.text('Model'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('canvas-command-dock')),
        matching: find.text('Model'),
      ),
      findsNothing,
    );
  });

  test('a headless command run reaches the document', () async {
    final container = workbenchContainer();
    final workspace = container.read(workspaceNotifierProvider.notifier);
    workspace.newDocument();

    final result = await workspace.runHeadless(
      'draw.line',
      args: {
        'start': [0, 0],
        'end': [10, 0],
      },
    );

    expect(result.status, CommandStatus.ok);
    expect(workspace.active!.document.entityCount, 1);
    expect(
      workspace.active!.document.entities.first,
      isA<LineEntity>().having((line) => line.length, 'length', 10),
    );
  });

  testWidgets('escape cancels even when chrome has focus', (tester) async {
    late Workspace workspace;
    await pumpWorkbench(
      tester,
      prepare: (container) {
        workspace = container.read(workspaceNotifierProvider.notifier)
          ..newDocument();
        workspace.active!.session.edit('LINE', (transaction) {
          transaction.add(
            const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(10, 0)),
          );
        });
        workspace.active!.selection.replace([
          workspace.active!.document.entities.single.id,
        ]);
      },
    );

    await tester.tap(find.byKey(const Key('activity-layers')));
    await tester.pump();
    expect(workspace.active!.selection.ids, isNotEmpty);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(workspace.active!.selection.ids, isEmpty);
  });

  testWidgets('escape clears a selection after the canvas takes focus', (
    tester,
  ) async {
    late Workspace workspace;
    await pumpWorkbench(
      tester,
      prepare: (container) {
        workspace = container.read(workspaceNotifierProvider.notifier)
          ..newDocument();
        workspace.active!.session.edit('LINE', (transaction) {
          transaction.add(
            const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(10, 0)),
          );
        });
        workspace.active!.selection.replace([
          workspace.active!.document.entities.single.id,
        ]);
      },
    );

    await tester.tap(find.byType(CadCanvas));
    await tester.pump();
    expect(workspace.active!.selection.ids, isNotEmpty);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(workspace.active!.selection.ids, isEmpty);
  });

  testWidgets('LINE collects points through the command hub', (tester) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;

    final pending = workspace.run('draw.line');
    await tester.pump();
    await tester.pump();

    final dock = find.byKey(const Key('canvas-command-dock'));
    final field = find.descendant(of: dock, matching: find.byType(TextField));
    await tester.enterText(field, '0,0');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.enterText(field, '10,0');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.enterText(field, 'finish');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    final result = await pending;
    await tester.pump();

    expect(result.isOk, isTrue, reason: result.message);
    expect(tab.document.entities.single, isA<LineEntity>());
    expect(_hasActiveInput(container), isFalse);
  });

  testWidgets('CIRCLE 2P collects its two points through the hub', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;

    final pending = workspace.run('draw.circle2p');
    await tester.pump();
    await tester.pump();

    final dock = find.byKey(const Key('canvas-command-dock'));
    final field = find.descendant(of: dock, matching: find.byType(TextField));
    for (final text in ['0,0', '10,0']) {
      await tester.enterText(field, text);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
    }
    final result = await pending;
    await tester.pump();

    expect(result.isOk, isTrue, reason: result.message);
    expect(tab.document.entities.single, isA<CircleEntity>());
    expect(_hasActiveInput(container), isFalse);
  });

  testWidgets('RECTANGLE previews the opposite corner after the first pick', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await gesture.moveTo(tester.getCenter(find.byType(CadCanvas)));
    await tester.pump();

    final pending = workspace.run('draw.rectangle');
    await tester.pump();
    await tester.pump();

    final dock = find.byKey(const Key('canvas-command-dock'));
    final field = find.descendant(of: dock, matching: find.byType(TextField));
    await tester.enterText(field, '0,0');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.pump();

    expect(tab.tools.activeTool, isA<PointPromptTool>());
    expect(
      tab.tools.buildOverlay().shapes.whereType<OverlayRect>(),
      isNotEmpty,
      reason: 'the second corner should rubber-band a rectangle',
    );

    await tester.enterText(field, '10,5');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    final result = await pending;
    await tester.pump();

    expect(result.isOk, isTrue, reason: result.message);
    expect(tab.document.entities.single, isA<PolylineEntity>());
  });

  testWidgets('ROTATE keeps a ghost while the angle is typed', (tester) async {
    late Workspace workspace;
    late int lineId;
    await pumpWorkbench(
      tester,
      prepare: (container) {
        workspace = container.read(workspaceNotifierProvider.notifier)
          ..newDocument();
        workspace.setSnapEnabled(false);
        workspace.setOrtho(false);
        workspace.setPolar(false);
        workspace.setShowGrid(false);
        workspace.active!.session.edit('LINE', (transaction) {
          lineId = transaction.add(
            const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(10, 0)),
          );
        });
      },
    );

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await gesture.moveTo(tester.getCenter(find.byType(CadCanvas)));
    await tester.pump();

    final pending = workspace.run(
      'edit.rotate',
      args: {
        'ids': [lineId],
      },
    );
    await tester.pump();
    await tester.pump();

    final dock = find.byKey(const Key('canvas-command-dock'));
    final field = find.descendant(of: dock, matching: find.byType(TextField));
    await tester.enterText(field, '0,0');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.pump();

    final tab = workspace.active!;
    expect(tab.tools.activeTool, isA<PreviewHoldTool>());
    expect(
      tab.tools.buildOverlay().shapes,
      isNotEmpty,
      reason: 'the rotation ghost should stay while the angle is typed',
    );

    await tester.enterText(field, '90');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    final result = await pending;
    await tester.pump();

    expect(result.isOk, isTrue, reason: result.message);
    final line = tab.document.entity(lineId)! as LineEntity;
    expect(line.end.x, closeTo(0, 1e-6));
    expect(line.end.y, closeTo(10, 1e-6));
  });

  testWidgets('POLYLINE collects an optional point run through the hub', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;

    final pending = workspace.run('draw.polyline');
    await tester.pump();
    await tester.pump();

    final dock = find.byKey(const Key('canvas-command-dock'));
    final field = find.descendant(of: dock, matching: find.byType(TextField));
    for (final text in ['0,0', '10,0', '10,10', 'finish']) {
      await tester.enterText(field, text);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
    }
    final result = await pending;
    await tester.pump();

    expect(result.isOk, isTrue, reason: result.message);
    expect(tab.document.entities.single, isA<PolylineEntity>());
    expect(_hasActiveInput(container), isFalse);
  });

  testWidgets('SPLINE collects its points through the hub', (tester) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;

    final pending = workspace.run('draw.spline');
    await tester.pump();
    await tester.pump();

    final dock = find.byKey(const Key('canvas-command-dock'));
    final field = find.descendant(of: dock, matching: find.byType(TextField));
    for (final text in ['0,0', '10,0', '5,5', 'finish']) {
      await tester.enterText(field, text);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
    }
    final result = await pending;
    await tester.pump();

    expect(result.isOk, isTrue, reason: result.message);
    expect(tab.document.entities.single, isA<SplineEntity>());
    expect(_hasActiveInput(container), isFalse);
  });

  testWidgets('LEADER collects a point run through the hub', (tester) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;

    final pending = workspace.run('draw.leader');
    await tester.pump();
    await tester.pump();

    final dock = find.byKey(const Key('canvas-command-dock'));
    final field = find.descendant(of: dock, matching: find.byType(TextField));
    for (final text in ['0,0', '10,5', 'finish']) {
      await tester.enterText(field, text);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
    }
    final result = await pending;
    await tester.pump();

    expect(result.isOk, isTrue, reason: result.message);
    expect(tab.document.entities.single, isA<LeaderEntity>());
    expect(_hasActiveInput(container), isFalse);
  });

  testWidgets('the blocks panel insert asks for the insertion point', (
    tester,
  ) async {
    final container = await pumpWorkbench(
      tester,
      document: true,
      prepare: (container) {
        container
            .read(workspaceNotifierProvider.notifier)
            .active!
            .document
            .addEntity(
              const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(10, 0)),
              blockName: 'WIDGET',
            );
      },
    );
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;

    await tester.tap(find.byKey(const Key('activity-blocks')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('block-insert-WIDGET')));
    await tester.pump();
    await tester.pump();

    expect(runningCommandOf(workspace), 'edit.insert');

    final dock = find.byKey(const Key('canvas-command-dock'));
    final field = find.descendant(of: dock, matching: find.byType(TextField));
    await tester.enterText(field, '2,3');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.pump();
    await tester.enterText(field, 'finish');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.pump();

    final insert = tab.document.entities.whereType<InsertEntity>().single;
    expect(insert.position, const Vec2(2, 3));
  });

  testWidgets('a selection prompt accepts picks without pressing Enter', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;
    final line = tab.document.addEntity(
      const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(10, 0)),
    );
    await tester.pump();

    final pending = workspace.run('edit.erase');
    await tester.pump();
    final activeId = workspace.state.activeSessionId!;
    expect(
      workspace.commandRuns.sessionIfAny(activeId)?.current?.kind,
      InputKind.selection,
    );
    expect(
      find.byKey(const Key('command-prompt-accept')),
      findsNothing,
      reason: 'nothing is selected yet',
    );
    // The count is part of the field hint, so it reads from the left.
    final dock = find.byKey(const Key('canvas-command-dock'));
    final l10n = AppLocalizations.of(tester.element(dock))!;
    TextField hubField() => tester.widget<TextField>(
      find.descendant(of: dock, matching: find.byType(TextField)),
    );
    expect(
      hubField().decoration?.hintText,
      contains(l10n.selected_count_min(0, 1)),
    );

    final canvas = tester.getRect(find.byType(CadCanvas));
    final middle = Offset(
      canvas.left + tab.viewport.viewport.toScreen(const Vec2(5, 0)).dx,
      canvas.top + tab.viewport.viewport.toScreen(const Vec2(5, 0)).dy,
    );
    await tester.tapAt(middle);
    await tester.pump();
    expect(hubField().decoration?.hintText, contains(l10n.selected_count(1)));
    expect(find.byKey(const Key('command-prompt-accept')), findsOneWidget);

    await tester.tap(find.byKey(const Key('command-prompt-accept')));
    await tester.pump();
    final result = await pending;
    await tester.pump();

    expect(result.isOk, isTrue);
    expect(tab.document.entity(line.id), isNull);
  });

  testWidgets('Enter accepts a selection step right after the first pick', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;
    final line = tab.document.addEntity(
      const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(10, 0)),
    );
    await tester.pump();

    final pending = workspace.run('edit.erase');
    await tester.pump();

    final canvas = tester.getRect(find.byType(CadCanvas));
    final screen = tab.viewport.viewport.toScreen(const Vec2(5, 0));
    await tester.tapAt(Offset(canvas.left + screen.dx, canvas.top + screen.dy));
    await tester.pump();
    expect(tab.selection.ids, contains(line.id));

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    final result = await pending;
    expect(result.isOk, isTrue, reason: result.message);
    expect(tab.document.entity(line.id), isNull);
  });

  testWidgets('clicking the canvas focuses the canvas, not the command line', (
    tester,
  ) async {
    await pumpWorkbench(tester, document: true);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();

    await tester.tap(find.byType(CadCanvas));
    await tester.pump();

    expect(FocusManager.instance.primaryFocus?.debugLabel, 'canvas');
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      isNot('command-line'),
    );
  });

  testWidgets('ctrl+c with nothing selected does not start a command', (
    tester,
  ) async {
    late Workspace workspace;
    await pumpWorkbench(
      tester,
      prepare: (container) {
        workspace = container.read(workspaceNotifierProvider.notifier)
          ..newDocument();
        workspace.active!.session.edit('LINE', (transaction) {
          transaction.add(
            const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(10, 0)),
          );
        });
      },
    );

    await tester.tap(find.byType(CadCanvas));
    await tester.pump();
    workspace.active!.selection.clear();
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
    await tester.pump();

    expect(workspace.clipboard.isEmpty, isTrue);
    expect(runningCommandOf(workspace), isNull);
    expect(workspace.state.notices, isEmpty);
  });

  testWidgets(
    'ctrl+c then ctrl+v in another drawing starts paste with a preview',
    (tester) async {
      late Workspace workspace;
      await pumpWorkbench(
        tester,
        prepare: (container) {
          workspace = container.read(workspaceNotifierProvider.notifier)
            ..newDocument();
          workspace.setSnapEnabled(false);
          workspace.setOrtho(false);
          workspace.setPolar(false);
          workspace.setShowGrid(false);
          workspace.active!.session.edit('LINE', (transaction) {
            transaction.add(
              const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(10, 0)),
            );
          });
          workspace.active!.selection.replace([
            workspace.active!.document.entities.single.id,
          ]);
        },
      );

      await tester.tap(find.byType(CadCanvas));
      await tester.pump();

      final tools = workspace.active!.tools;
      var repaints = 0;
      void onRepaint() => repaints++;
      tools.addListener(onRepaint);
      addTearDown(() => tools.removeListener(onRepaint));

      await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
      await tester.pump();
      expect(repaints, greaterThan(0));
      expect(tools.buildOverlay().selectedIds, isEmpty);
      expect(
        workspace.clipboard.isEmpty,
        isFalse,
        reason: workspace.commandLine.state.lines
            .map((e) => e.text)
            .join(' | '),
      );
      expect(runningCommandOf(workspace), isNull);
      expect(workspace.active!.selection.ids, isEmpty);
      expect(workspace.state.notices, isEmpty);

      workspace.newDocument();
      await tester.pump();
      await tester.tap(find.byType(CadCanvas));
      await tester.pump();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
      await tester.pump();
      expect(runningCommandOf(workspace), 'edit.pasteClip');
      expect(workspace.active!.tools.activeTool, isA<PointPromptTool>());

      final dest = workspace.active!;
      expect(dest.document.entityCount, 0);
      expect(
        dest.tools.buildOverlay().shapes,
        isNotEmpty,
        reason: 'paste preview should appear at the last cursor',
      );

      await tester.tap(find.byType(CadCanvas));
      await tester.pump();
      expect(dest.document.entityCount, greaterThan(0));
    },
  );

  testWidgets('ctrl+v in the assistant composer does not paste on the canvas', (
    tester,
  ) async {
    late Workspace workspace;
    await pumpWorkbench(
      tester,
      prepare: (container) {
        container
            .read(assistantAccountsNotifierProvider.notifier)
            .setApiKey('sk-test');
        workspace = container.read(workspaceNotifierProvider.notifier)
          ..newDocument();
        workspace.setSnapEnabled(false);
        workspace.setShowGrid(false);
        workspace.active!.session.edit('LINE', (transaction) {
          transaction.add(
            const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(10, 0)),
          );
        });
        workspace.active!.selection.replace([
          workspace.active!.document.entities.single.id,
        ]);
      },
    );

    await tester.tap(find.byType(CadCanvas));
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
    await tester.pump();
    expect(workspace.clipboard.isEmpty, isFalse);

    workspace.revealPanel('ai');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('assistant-composer-card')),
        matching: find.byType(TextField),
      ),
    );
    await tester.pump();
    expect(
      _focusInside(const Key('assistant-composer-card')),
      isTrue,
      reason: 'the composer must have focus before paste',
    );

    await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
    await tester.pump();
    expect(runningCommandOf(workspace), isNot('edit.pasteClip'));
  });

  testWidgets('hovering a bbox chip in a reply strokes that box', (
    tester,
  ) async {
    late Workspace workspace;
    late AssistantNotifier ai;
    await pumpWorkbench(
      tester,
      prepare: (container) {
        workspace = container.read(workspaceNotifierProvider.notifier)
          ..newDocument();
        ai = container.read(assistantNotifierProvider.notifier);
      },
    );
    final tab = workspace.active!;
    ai.state.activeChat.conversation.addAssistant(
      '区域 @bbox[tab=${tab.session.id} x1=0 y1=0 x2=100 y2=50]',
    );
    workspace.revealPanel('ai');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    final chip = find.byKey(const Key('assistant-pin-chip'));
    expect(chip, findsOneWidget);
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await tester.pump();
    await gesture.moveTo(tester.getCenter(chip));
    await tester.pump();

    expect(ai.state.hoverFrame, [0, 0, 100, 50]);
    expect(find.byKey(const Key('canvas-bbox-hover')), findsOneWidget);

    await gesture.moveTo(Offset.zero);
    await tester.pump();
    expect(ai.state.hoverFrame, isNull);
    expect(find.byKey(const Key('canvas-bbox-hover')), findsNothing);
  });

  test('every registered command has a description for the model', () {
    final registry = workbenchContainer()
        .read(workspaceNotifierProvider.notifier)
        .commands;

    // A command with no description is a tool the model cannot use correctly,
    // so this is enforced rather than left to reviewers.
    for (final descriptor in registry.all) {
      expect(
        descriptor.description,
        isNotEmpty,
        reason: '${descriptor.id} needs a description',
      );
    }
  });

  test('command aliases are unique across the registry', () {
    final registry = workbenchContainer()
        .read(workspaceNotifierProvider.notifier)
        .commands;

    final seen = <String, String>{};
    for (final descriptor in registry.all) {
      for (final alias in descriptor.aliases) {
        final previous = seen[alias];
        expect(
          previous,
          isNull,
          reason:
              'Alias "$alias" is claimed by both $previous and ${descriptor.id}',
        );
        seen[alias] = descriptor.id;
      }
    }
  });

  testWidgets('the blocks panel lists insertable blocks and opens one', (
    tester,
  ) async {
    final container = await pumpWorkbench(
      tester,
      document: true,
      prepare: (container) {
        final document = container
            .read(workspaceNotifierProvider.notifier)
            .active!
            .document;
        document.addEntity(
          const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(10, 0)),
          blockName: 'WIDGET',
        );
        document.addEntity(
          const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(1, 0)),
          blockName: '*U22',
        );
        document.putBlock(document.blocks['*U22']!.copyWith(isAnonymous: true));
        document.putBlock(
          const BlockRecord(name: 'XREF1', xrefPath: 'other.dwg'),
        );
      },
    );
    final workspace = container.read(workspaceNotifierProvider.notifier);

    await tester.tap(find.byKey(const Key('activity-blocks')));
    await tester.pump();

    expect(find.byKey(const Key('blocks-panel')), findsOneWidget);
    expect(find.text('WIDGET'), findsOneWidget);
    expect(find.text('XREF1'), findsOneWidget);
    expect(find.byKey(const Key('block-xref-XREF1')), findsOneWidget);
    expect(find.text('*U22'), findsNothing);
    expect(find.text('*Model_Space'), findsNothing);

    await tester.tap(find.byKey(const Key('block-row-WIDGET')));
    await tester.pump();
    await tester.pump();

    final document = workspace.active!.document;
    expect(document.editedBlockName, 'WIDGET');
    expect(find.byKey(const Key('canvas-block-edit')), findsOneWidget);
    expect(find.text('Editing block WIDGET'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('canvas-block-edit')),
        matching: find.text('Close'),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(document.isEditingBlock, isFalse);
    expect(document.currentBlockName, document.modelSpaceBlockName);
    expect(find.byKey(const Key('canvas-block-edit')), findsNothing);
  });

  testWidgets('the attribute editor opens the block definition', (
    tester,
  ) async {
    final container = await pumpWorkbench(
      tester,
      document: true,
      prepare: (container) {
        final document = container
            .read(workspaceNotifierProvider.notifier)
            .active!
            .document;
        document.addEntity(
          const AttdefEntity(
            id: 0,
            position: Vec2.zero(),
            tag: 'DWGNO',
            prompt: 'Drawing number',
            defaultValue: 'JS.001',
          ),
          blockName: 'WIDGET',
        );
        document.addEntity(
          const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(10, 0)),
          blockName: 'WIDGET',
        );
        document.addEntity(
          const InsertEntity(
            id: 0,
            blockName: 'WIDGET',
            position: Vec2(20, 0),
            attributes: {'DWGNO': 'JS.014'},
          ),
        );
      },
    );
    final tab = container.read(workspaceNotifierProvider.notifier).active!;
    final insert = tab.document.entities.whereType<InsertEntity>().firstWhere(
      (entity) => entity.blockName == 'WIDGET',
    );
    tab.session.selection.replace([insert.id]);
    await tester.pump();

    // The properties panel no longer carries the block definition pencil.
    expect(find.byKey(const Key('property-edit-block')), findsNothing);

    await tester.tap(find.byKey(const Key('property-edit-object')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('attribute-editor-card')), findsOneWidget);
    final editBlock = find.byKey(const Key('attribute-edit-block'));
    expect(editBlock, findsOneWidget);
    expect(tester.widget(editBlock), isA<OutlinedButton>());
    expect(
      tester.widget(find.byKey(const Key('attribute-edit-cancel'))),
      isA<OutlinedButton>(),
    );
    expect(
      tester.widget(find.byKey(const Key('attribute-edit-save'))),
      isA<FilledButton>(),
    );
    final blockRect = tester.getRect(editBlock);
    final cancelRect = tester.getRect(
      find.byKey(const Key('attribute-edit-cancel')),
    );
    final saveRect = tester.getRect(
      find.byKey(const Key('attribute-edit-save')),
    );
    expect(blockRect.center.dy, closeTo(cancelRect.center.dy, 0.5));
    expect(saveRect.center.dy, closeTo(blockRect.center.dy, 0.5));

    // The window parks near the insert; lift it clear of the canvas HUD so
    // the footer buttons are tappable in the test viewport.
    await tester.drag(
      find.byKey(const Key('attribute-editor-move')),
      const Offset(0, -320),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('attribute-edit-DWGNO')),
      'JS.020',
    );
    await tester.tap(editBlock);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('attribute-editor-card')), findsNothing);
    expect(
      (tab.document.entity(insert.id)! as InsertEntity).attributes['DWGNO'],
      'JS.020',
    );
    expect(tab.document.editedBlockName, 'WIDGET');
    expect(find.byKey(const Key('canvas-block-edit')), findsOneWidget);
    expect(find.text('Editing block WIDGET'), findsOneWidget);
  });

  testWidgets('an anonymous block has no block definition button', (
    tester,
  ) async {
    final container = await pumpWorkbench(
      tester,
      document: true,
      prepare: (container) {
        final document = container
            .read(workspaceNotifierProvider.notifier)
            .active!
            .document;
        document.addEntity(
          const AttdefEntity(
            id: 0,
            position: Vec2.zero(),
            tag: 'DWGNO',
            prompt: 'Drawing number',
            defaultValue: 'JS.001',
          ),
          blockName: '*U9',
        );
        document.addEntity(
          const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(1, 0)),
          blockName: '*U9',
        );
        document.putBlock(document.blocks['*U9']!.copyWith(isAnonymous: true));
        document.addEntity(
          const InsertEntity(
            id: 0,
            blockName: '*U9',
            position: Vec2(1, 1),
            attributes: {'DWGNO': 'JS.014'},
          ),
        );
      },
    );
    final tab = container.read(workspaceNotifierProvider.notifier).active!;
    final insert = tab.document.entities.whereType<InsertEntity>().firstWhere(
      (entity) => entity.blockName == '*U9',
    );
    tab.session.selection.replace([insert.id]);
    await tester.pump();

    await tester.tap(find.byKey(const Key('property-edit-object')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('attribute-editor-card')), findsOneWidget);
    expect(find.byKey(const Key('attribute-edit-block')), findsNothing);
  });

  testWidgets('properties show an attribute definition and its insert value', (
    tester,
  ) async {
    final container = await pumpWorkbench(
      tester,
      document: true,
      prepare: (container) {
        final document = container
            .read(workspaceNotifierProvider.notifier)
            .active!
            .document;
        document.addEntity(
          const AttdefEntity(
            id: 0,
            position: Vec2.zero(),
            tag: 'DWGNO',
            prompt: 'Drawing number',
            defaultValue: 'JS.001',
          ),
          blockName: 'WIDGET',
        );
        document.addEntity(
          const AttdefEntity(
            id: 0,
            position: Vec2(0, -10),
            tag: 'TITLE',
            prompt: 'Title',
            defaultValue: 'SHEET',
            constant: true,
          ),
          blockName: 'WIDGET',
        );
        document.addEntity(
          const AttdefEntity(
            id: 0,
            position: Vec2(0, -20),
            tag: 'NOTE',
            prompt: 'Note',
            defaultValue: '',
          ),
          blockName: 'WIDGET',
        );
        document.addEntity(
          const InsertEntity(
            id: 0,
            blockName: 'WIDGET',
            position: Vec2(20, 0),
            attributes: {
              'DWGNO': 'JS.014',
              'NOTE': r'{\fSimSun|b0|i0|c134|p2;文A}',
            },
          ),
        );
      },
    );
    final tab = container.read(workspaceNotifierProvider.notifier).active!;
    final definition = tab.document.entities
        .whereType<AttdefEntity>()
        .firstWhere((entity) => entity.tag == 'DWGNO');
    tab.session.selection.replace([definition.id]);
    await tester.pump();

    expect(find.text('Attributes'), findsOneWidget);
    expect(find.text('DWGNO'), findsOneWidget);
    expect(find.text('Drawing number'), findsOneWidget);
    expect(find.text('JS.001'), findsOneWidget);
    expect(find.text('Contents'), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const Key('property-attdef-default')),
        matching: find.byIcon(Icons.chevron_right),
      ),
      findsNothing,
    );
    expect(find.byKey(const Key('property-edit-object')), findsOneWidget);

    final insert = tab.document.entities.whereType<InsertEntity>().single;
    tab.session.selection.replace([insert.id]);
    await tester.pump();

    expect(find.text('JS.014'), findsOneWidget);
    expect(find.text('JS.001'), findsNothing);
    expect(find.text('SHEET'), findsOneWidget);
    expect(find.text('文A'), findsOneWidget);
    expect(find.textContaining('SimSun'), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const Key('property-insert-attr-DWGNO')),
        matching: find.byIcon(Icons.chevron_right),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('property-insert-attr-TITLE')),
        matching: find.byIcon(Icons.chevron_right),
      ),
      findsNothing,
    );
  });

  testWidgets('block info edits the name and description in one dialog', (
    tester,
  ) async {
    final container = await pumpWorkbench(
      tester,
      document: true,
      prepare: (container) {
        container
            .read(workspaceNotifierProvider.notifier)
            .active!
            .document
            .putBlock(
              const BlockRecord(name: 'WIDGET', description: 'Old text'),
            );
      },
    );
    final workspace = container.read(workspaceNotifierProvider.notifier);
    await tester.tap(find.byKey(const Key('activity-blocks')));
    await tester.pump();

    await tester.tap(find.byKey(const Key('block-more-WIDGET')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('block-menu-info')));
    await tester.pumpAndSettle();

    expect(find.text('Edit block info'), findsOneWidget);
    expect(find.text('Old text'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('block-info-name')), 'PART');
    await tester.enterText(
      find.byKey(const Key('block-info-description')),
      'Part block',
    );
    await tester.tap(find.byKey(const Key('block-info-save')));
    await tester.pumpAndSettle();

    final document = workspace.active!.document;
    expect(document.blocks.containsKey('WIDGET'), isFalse);
    expect(document.blocks['PART']!.description, 'Part block');
    expect(_hasActiveInput(container), isFalse);
  });

  testWidgets('a layout edit asks for the new name in the editor', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    await tester.tap(find.byKey(const Key('activity-layouts')));
    await tester.pump();
    expect(
      (await workspace.run('layout.new', args: {'name': 'Layout1'})).isOk,
      isTrue,
    );
    await tester.pump();

    await tester.tap(find.byKey(const Key('layout-more-Layout1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('layout-menu-edit')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('layout-editor')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('layout-editor-name')),
      'SHEET',
    );
    await tester.tap(find.byKey(const Key('layout-editor-save')));
    await tester.pumpAndSettle();

    final names = workspace.active!.document.layouts.map((item) => item.name);
    expect(names, isNot(contains('Layout1')));
    expect(names, contains('SHEET'));
    expect(_hasActiveInput(container), isFalse);
  });
}

bool _focusInside(Key key) {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context == null) return false;
  var found = false;
  context.visitAncestorElements((element) {
    if (element.widget.key == key) {
      found = true;
      return false;
    }
    return true;
  });
  return found;
}

/// [key] sits in the center column. The canvas is wider, under the sidebar.
void _expectViewportCenter(
  WidgetTester tester,
  Key key, {
  bool vertical = false,
}) {
  final hud = tester.getRect(find.byKey(const Key('canvas-hud')));
  final rect = tester.getRect(find.byKey(key));
  expect(rect.center.dx, closeTo(hud.center.dx, 1));
  if (vertical) {
    expect(rect.center.dy, closeTo(hud.center.dy, 1));
  }
  final canvas = tester.getRect(find.byType(CadCanvas));
  expect((canvas.center.dx - hud.center.dx).abs(), greaterThan(20));
}

class _PausedDrawingFiles extends DrawingFileService {
  _PausedDrawingFiles(this._gate) : super();

  final Completer<void> _gate;

  @override
  Future<OpenedDrawing> open(String path) async {
    await _gate.future;
    return OpenedDrawing(document: CadDocument());
  }
}
