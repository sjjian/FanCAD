import 'dart:async';

import 'package:fancad/fancad.dart';
import 'package:fancad/screen/workspace/gui_command_launcher.dart';
import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/workbench.dart';
import '../../support/workspace.dart';

/// Opens the same GUI form the command hub would open.
Future<void> _openGuiCommand(
  WidgetTester tester,
  ProviderContainer container,
  String commandId,
) async {
  final workspace = container.read(workspaceNotifierProvider.notifier);
  final descriptor = workspace.visibleCommands.find(commandId);
  expect(descriptor, isNotNull, reason: 'missing command $commandId');
  // The form stays open until the test taps it, so do not await the dialog.
  unawaited(
    runCommandFromGui(
      tester.element(find.byType(Workbench)),
      workspace,
      descriptor!,
    ),
  );
  await tester.pumpAndSettle();
}

/// Types into the canvas command line, as the command hub does.
Future<void> _runCommandLine(WidgetTester tester, String text) async {
  final field = find.descendant(
    of: find.byKey(const Key('canvas-command-dock')),
    matching: find.byType(TextField),
  );
  await tester.enterText(field, text);
  await tester.pump();
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the Units command opens a unit menu from the command launcher', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;

    await _openGuiCommand(tester, container, 'view.units');

    expect(find.byKey(const Key('command-unit-4')), findsOneWidget);
    await tester.tap(find.byKey(const Key('command-unit-4')));
    await tester.pumpAndSettle();

    expect(tab.document.insUnits, InsUnits.millimeters);
    expect(
      container.read(commandLineNotifierProvider.notifier).activePrompt,
      isNull,
    );
  });

  testWidgets('New Block asks for a name from the command line', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;

    await _runCommandLine(tester, 'bnew');

    expect(find.byKey(const Key('new-block-dialog')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('new-block-name')), 'FRAME');
    await tester.tap(find.byKey(const Key('new-block-save')));
    await tester.pumpAndSettle();

    expect(tab.document.blocks['FRAME'], isNotNull);
    expect(tab.document.editedBlockName, 'FRAME');
  });

  testWidgets('Insert asks for a block through the candidate list', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;
    tab.document
      ..putBlock(const BlockRecord(name: 'PART'))
      ..putBlock(const BlockRecord(name: 'PANEL'));

    await _runCommandLine(tester, 'INSERT');
    expect(workspace.commandLine.isAwaitingInput, isTrue);
    expect(find.byKey(const Key('command-candidates')), findsNothing);

    final field = find.descendant(
      of: find.byKey(const Key('canvas-command-dock')),
      matching: find.byType(TextField),
    );
    await tester.enterText(field, 'PAR');
    await tester.pump();
    expect(find.byKey(const Key('command-candidates')), findsOneWidget);
    final part = find.byKey(const Key('command-candidate-PART'));
    expect(part, findsOneWidget);
    expect(find.byKey(const Key('command-candidate-PANEL')), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(workspace.commandLine.isAwaitingInput, isTrue);
    expect(runningCommandOf(workspace), 'edit.insert');
    expect(workspace.commandLine.activePrompt?.message, contains('point'));

    workspace.commandLine.cancelPending();
    await tester.pump();
  });

  testWidgets('the candidate list sits on the field and above it', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;
    tab.document.putBlock(const BlockRecord(name: 'PART'));

    await _runCommandLine(tester, 'INSERT');
    final field = find.descendant(
      of: find.byKey(const Key('canvas-command-dock')),
      matching: find.byType(TextField),
    );
    await tester.tap(field);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();

    final fieldRect = tester.getRect(field);
    final listRect = tester.getRect(
      find.byKey(const Key('command-candidates')),
    );
    expect(listRect.left, closeTo(fieldRect.left, 0.5));
    expect(fieldRect.top - listRect.bottom, closeTo(commandCandidateGap, 0.5));
    expect(listRect.width, lessThanOrEqualTo(commandCandidateMaxWidth));

    workspace.commandLine.cancelPending();
    await tester.pump();
  });

  testWidgets('Down opens candidates, Tab completes, Escape closes first', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;
    tab.document.putBlock(const BlockRecord(name: 'PART'));

    await _runCommandLine(tester, 'INSERT');
    final field = find.descendant(
      of: find.byKey(const Key('canvas-command-dock')),
      matching: find.byType(TextField),
    );
    await tester.tap(field);
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    final state = workspace.promptControlsFor(workspace.state.activeSessionId!);
    expect(state?.candidatesOpen, isTrue);
    expect(find.byKey(const Key('command-candidates')), findsOneWidget);
    // The highlighted row is an acceptable answer, so Enter appears.
    expect(find.byKey(const Key('command-prompt-accept')), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.byKey(const Key('command-candidates')), findsNothing);
    expect(workspace.commandLine.isAwaitingInput, isTrue);
    // Escape only closes the list. Enter must disappear with it instead of
    // submitting the still-unconfirmed text.
    expect(find.byKey(const Key('command-prompt-accept')), findsNothing);

    await tester.enterText(field, 'PAR');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(
      tester.widget<TextField>(field).controller?.text,
      'PART',
      reason: 'Tab fills the field without advancing',
    );
    expect(workspace.commandLine.isAwaitingInput, isTrue);

    workspace.commandLine.cancelPending();
    await tester.pump();
  });

  testWidgets('a tap outside the field closes the candidate list', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;
    tab.document.putBlock(const BlockRecord(name: 'PART'));

    await _runCommandLine(tester, 'INSERT');
    final field = find.descendant(
      of: find.byKey(const Key('canvas-command-dock')),
      matching: find.byType(TextField),
    );
    await tester.tap(field);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(find.byKey(const Key('command-candidates')), findsOneWidget);

    await tester.tap(find.byKey(const Key('canvas-prompt-hud')));
    await tester.pump();
    expect(find.byKey(const Key('command-candidates')), findsNothing);
    expect(workspace.commandLine.isAwaitingInput, isTrue);

    workspace.commandLine.cancelPending();
    await tester.pump();
  });

  testWidgets('a waiting candidate prompt offers no mode switch', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;
    tab.document.putBlock(const BlockRecord(name: 'PART'));

    await _runCommandLine(tester, 'INSERT');
    final field = find.descendant(
      of: find.byKey(const Key('canvas-command-dock')),
      matching: find.byType(TextField),
    );
    await tester.tap(field);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(find.byKey(const Key('command-candidates')), findsOneWidget);

    // Search would stack its own results over the candidate list, so the hub
    // keeps the prompt and hides the switch rather than switching modes.
    expect(find.byKey(const Key('canvas-hud-mode-switch')), findsNothing);
    expect(find.byKey(const Key('command-candidates')), findsOneWidget);
    expect(tab.textSearch.open, isFalse);
    expect(workspace.commandLine.isAwaitingInput, isTrue);

    workspace.commandLine.cancelPending();
    await tester.pump();
  });

  testWidgets('a selected block prefills its name but still waits for Enter', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;
    tab.document
      ..putBlock(const BlockRecord(name: 'PART'))
      ..putBlock(const BlockRecord(name: 'PANEL'));
    final insert = tab.document.addEntity(
      const InsertEntity(id: 0, blockName: 'PART', position: Vec2.zero()),
    );
    tab.selection.replace([insert.id]);
    await tester.pump();

    await _runCommandLine(tester, 'INSERT');

    final field = find.descendant(
      of: find.byKey(const Key('canvas-command-dock')),
      matching: find.byType(TextField),
    );
    expect(tester.widget<TextField>(field).controller?.text, 'PART');
    expect(find.byKey(const Key('command-candidates')), findsNothing);
    expect(find.byKey(const Key('command-prompt-accept')), findsOneWidget);

    // An untouched prefill is not a query: Down shows every block again.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(find.byKey(const Key('command-candidate-PART')), findsOneWidget);
    expect(find.byKey(const Key('command-candidate-PANEL')), findsOneWidget);

    workspace.commandLine.cancelPending();
    await tester.pump();
  });

  testWidgets('no selection leaves a destructive layer prompt empty', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;
    tab.document.putLayer(const LayerDef(name: 'WALLS'));
    await tester.pump();

    await _runCommandLine(tester, 'clayer');

    final field = find.descendant(
      of: find.byKey(const Key('canvas-command-dock')),
      matching: find.byType(TextField),
    );
    expect(tester.widget<TextField>(field).controller?.text, isEmpty);
    expect(find.byKey(const Key('command-prompt-accept')), findsNothing);

    await tester.enterText(field, 'WALLS');
    await tester.pump();
    expect(find.byKey(const Key('command-prompt-accept')), findsOneWidget);

    workspace.commandLine.cancelPending();
    await tester.pump();
  });

  testWidgets('a selected object prefills its layer name', (tester) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;
    tab.document.putLayer(const LayerDef(name: 'WALLS'));
    final line = tab.document.addEntity(
      const LineEntity(
        id: 0,
        start: Vec2.zero(),
        end: Vec2(1, 0),
        props: EntityProps(layer: 'WALLS'),
      ),
    );
    tab.selection.replace([line.id]);
    await tester.pump();

    await _runCommandLine(tester, 'clayer');

    final field = find.descendant(
      of: find.byKey(const Key('canvas-command-dock')),
      matching: find.byType(TextField),
    );
    expect(tester.widget<TextField>(field).controller?.text, 'WALLS');
    expect(find.byKey(const Key('command-prompt-accept')), findsOneWidget);

    workspace.commandLine.cancelPending();
    await tester.pump();
  });

  testWidgets('an empty block list says the drawing has none', (tester) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);

    await _runCommandLine(tester, 'INSERT');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();

    expect(find.byKey(const Key('command-candidates-empty')), findsOneWidget);
    expect(find.text('This drawing has no blocks.'), findsOneWidget);

    workspace.commandLine.cancelPending();
    await tester.pump();
  });

  testWidgets('a layer command picks a name from the candidate list', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;
    tab.document.putLayer(const LayerDef(name: 'WALLS'));

    await _runCommandLine(tester, 'clayer');
    expect(workspace.commandLine.isAwaitingInput, isTrue);

    final field = find.descendant(
      of: find.byKey(const Key('canvas-command-dock')),
      matching: find.byType(TextField),
    );
    await tester.enterText(field, 'WAL');
    await tester.pump();
    expect(find.byKey(const Key('command-candidate-WALLS')), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(tab.document.currentLayer, 'WALLS');
    expect(workspace.commandLine.isAwaitingInput, isFalse);
  });

  testWidgets('Block with a selection starts the command, not a form', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;
    final line = tab.document.addEntity(
      const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(10, 0)),
    );
    tab.selection.replace([line.id]);
    await tester.pump();

    await _runCommandLine(tester, 'B');
    expect(workspace.commandLine.isAwaitingInput, isTrue);
    expect(find.byKey(const Key('block-editor-save')), findsNothing);
    // The selection count reads with the prompt inside the field, not as a
    // separate status pinned to the right of the hub.
    final dock = find.byKey(const Key('canvas-command-dock'));
    final field = find.descendant(of: dock, matching: find.byType(TextField));
    final l10n = AppLocalizations.of(tester.element(dock))!;
    expect(
      tester.widget<TextField>(field).decoration?.hintText,
      contains(l10n.selected_count(1)),
    );

    await tester.tap(find.byKey(const Key('command-prompt-accept')));
    await tester.pump();
    expect(workspace.commandLine.activePrompt?.message, contains('block name'));

    await tester.enterText(field, 'PART');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(workspace.commandLine.activePrompt?.message, contains('base'));

    workspace.commandLine.cancelPending();
    await tester.pump();
  });

  testWidgets('Enter accepts a step when no field has focus', (tester) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;
    final line = tab.document.addEntity(
      const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(10, 0)),
    );

    final pending = workspace.run('edit.erase');
    // Guarded so a regression fails the expectation below instead of hanging
    // on a prompt that never resolves.
    final guarded = pending.then(
      (result) => result,
      onError: (Object _) => const CommandResult.cancelled(),
    );
    unawaited(guarded);
    await tester.pump();
    tab.selection.replace([line.id]);
    await tester.pump();

    // A click can leave focus on a chrome chip instead of the canvas.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    expect(FocusManager.instance.primaryFocus?.debugLabel, isNot('canvas'));

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(workspace.commandLine.isAwaitingInput, isFalse);

    final result = await guarded;
    expect(result.isOk, isTrue, reason: result.message);
    expect(tab.document.entity(line.id), isNull);
  });

  testWidgets('Block takes Enter after the first pick', (tester) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;
    final line = tab.document.addEntity(
      const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(10, 0)),
    );
    await tester.pump();

    await _runCommandLine(tester, 'B');
    expect(workspace.commandLine.isAwaitingInput, isTrue);

    final canvas = tester.getRect(find.byType(CadCanvas));
    final screen = tab.viewport.viewport.toScreen(const Vec2(5, 0));
    await tester.tapAt(Offset(canvas.left + screen.dx, canvas.top + screen.dy));
    await tester.pump();
    expect(tab.selection.ids, contains(line.id));

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(workspace.commandLine.activePrompt?.message, contains('block name'));

    workspace.commandLine.cancelPending();
    await tester.pump();
  });

  testWidgets('Block rejects an existing name inside the field', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;
    tab.document.putBlock(const BlockRecord(name: 'PART'));
    final line = tab.document.addEntity(
      const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(10, 0)),
    );
    tab.selection.replace([line.id]);
    await tester.pump();

    await _runCommandLine(tester, 'B');
    await tester.tap(find.byKey(const Key('command-prompt-accept')));
    await tester.pump();
    expect(workspace.commandLine.activePrompt?.message, contains('block name'));

    final field = find.descendant(
      of: find.byKey(const Key('canvas-command-dock')),
      matching: find.byType(TextField),
    );
    await tester.enterText(field, 'part');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    // The command's own validator explains the rejection; Enter stays hidden.
    expect(workspace.commandLine.activePrompt?.message, contains('block name'));
    expect(
      tester.widget<Text>(find.byKey(const Key('command-input-error'))).data,
      contains('already exists'),
    );
    expect(find.byKey(const Key('command-prompt-accept')), findsNothing);

    workspace.commandLine.cancelPending();
    await tester.pump();
  });

  testWidgets('a successful command leaves no card above the canvas', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;
    final line = tab.document.addEntity(
      const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(10, 0)),
    );

    final erased = await workspace.run(
      'edit.erase',
      args: {
        'ids': [line.id],
      },
    );
    expect(erased.isOk, isTrue, reason: erased.message);
    await tester.pump();
    expect(find.byKey(const Key('canvas-command-result')), findsNothing);

    final selected = await workspace.run('select.all');
    expect(selected.isOk, isTrue, reason: selected.message);
    await tester.pump();
    expect(find.byKey(const Key('canvas-command-result')), findsNothing);
  });

  testWidgets('Block opens the new definition for editing', (tester) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;
    final line = tab.document.addEntity(
      const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(10, 0)),
    );

    final result = await workspace.run(
      'edit.block',
      args: {
        'ids': [line.id],
        'name': 'PART',
        'base': [0, 0],
      },
    );
    expect(result.isOk, isTrue, reason: result.message);
    await tester.pump();

    // The editor says what was created better than a line of text, so the
    // canvas mode banner replaces the result card.
    expect(tab.document.editedBlockName, 'PART');
    expect(find.byKey(const Key('canvas-block-edit')), findsOneWidget);
    expect(find.byKey(const Key('canvas-command-result')), findsNothing);
    // The sidebar follows the canvas into block edit.
    expect(container.read(layoutNotifierProvider).sidebarView, 'blocks');

    await workspace.run('block.close');
    await tester.pump();
    // Leaving the editor is its own confirmation: the layout is back.
    expect(find.byKey(const Key('canvas-block-edit')), findsNothing);
    expect(find.byKey(const Key('canvas-command-result')), findsNothing);
  });

  testWidgets('a canvas warning waits its turn behind a command failure', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;
    tab.session.edit('Hide', (tx) {
      tx.putLayer(const LayerDef(name: '0', visible: false));
    });
    await tester.pump();
    expect(find.byKey(const Key('canvas-layers-off')), findsOneWidget);

    // Layer 0 already exists, so this fails and earns the error card.
    final result = await workspace.run('layer.new', args: {'name': '0'});
    expect(result.isFailed, isTrue, reason: result.message);
    await tester.pump();

    // The warning had the same slot; the error is newer, so it shows first.
    expect(find.byKey(const Key('canvas-command-result')), findsOneWidget);
    expect(find.byKey(const Key('canvas-layers-off')), findsNothing);

    await tester.pump(const Duration(seconds: 4));
    expect(find.byKey(const Key('canvas-command-result')), findsNothing);
    expect(find.byKey(const Key('canvas-layers-off')), findsOneWidget);
  });

  testWidgets('Quick Select runs from a filter and layer choice', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;
    tab.document.putLayer(const LayerDef(name: 'A'));
    final onA = tab.document.addEntity(
      const LineEntity(
        id: 0,
        start: Vec2.zero(),
        end: Vec2(4, 0),
        props: EntityProps(layer: 'A'),
      ),
    );
    tab.document.addEntity(
      const LineEntity(id: 0, start: Vec2(0, 1), end: Vec2(4, 1)),
    );
    await tester.pump();

    await _openGuiCommand(tester, container, 'select.query');

    expect(find.byKey(const Key('select-filter-layer')), findsOneWidget);
    await tester.tap(find.byKey(const Key('select-filter-layer')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('command-layer-A')), findsOneWidget);
    await tester.tap(find.byKey(const Key('command-layer-A')));
    await tester.pumpAndSettle();

    expect(tab.selection.ids, {onA.id});
    expect(
      container.read(commandLineNotifierProvider.notifier).activePrompt,
      isNull,
    );
  });

  testWidgets('Block Info edits a description from the command launcher', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;
    tab.document.putBlock(
      const BlockRecord(name: 'PART', description: 'Old text'),
    );
    await tester.pump();

    await _openGuiCommand(tester, container, 'block.update');

    final field = find.descendant(
      of: find.byKey(const Key('canvas-command-dock')),
      matching: find.byType(TextField),
    );
    await tester.enterText(field, 'PART');
    await tester.pump();
    expect(find.byKey(const Key('command-candidate-PART')), findsOneWidget);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('block-info-dialog')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('block-info-description')),
      'New text',
    );
    await tester.tap(find.byKey(const Key('block-info-save')));
    await tester.pumpAndSettle();

    expect(tab.document.blocks['PART']!.description, 'New text');
  });

  testWidgets('Layer Info picks a layer by candidate, then opens the form', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;
    tab.document.putLayer(const LayerDef(name: 'WALLS'));
    await tester.pump();

    await _openGuiCommand(tester, container, 'layer.update');

    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'command-line',
      reason: 'a prompt opened from the command list takes the field',
    );
    final field = find.descendant(
      of: find.byKey(const Key('canvas-command-dock')),
      matching: find.byType(TextField),
    );
    await tester.enterText(field, 'WAL');
    await tester.pump();
    expect(find.byKey(const Key('command-candidate-WALLS')), findsOneWidget);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('layer-editor-name')), findsOneWidget);
    await tester.tap(find.byKey(const Key('layer-editor-cancel')));
    await tester.pumpAndSettle();
  });

  testWidgets('Rectangular Array collects its numbers in a form', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;
    final line = tab.document.addEntity(
      const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(1, 0)),
    );
    tab.session.selection.replace([line.id]);
    await tester.pump();

    await _openGuiCommand(tester, container, 'edit.array');

    expect(find.byKey(const Key('array-form-apply')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('array-columns')), '2');
    await tester.enterText(find.byKey(const Key('array-rows')), '2');
    await tester.enterText(find.byKey(const Key('array-column-spacing')), '10');
    await tester.enterText(find.byKey(const Key('array-row-spacing')), '5');
    await tester.pump();
    expect(
      tester
          .widget<SettingsTextField>(find.byKey(const Key('array-columns')))
          .controller
          .text,
      '2',
    );
    expect(
      tester
          .widget<SettingsTextField>(find.byKey(const Key('array-rows')))
          .controller
          .text,
      '2',
    );
    await tester.tap(find.byKey(const Key('array-form-apply')));
    await tester.pumpAndSettle();

    expect(tab.document.entities.length, 4);
    expect(
      container.read(commandLineNotifierProvider.notifier).activePrompt,
      isNull,
    );
  });

  testWidgets('Rectangular Array without a selection asks for objects first', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;
    final line = tab.document.addEntity(
      const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(1, 0)),
    );
    await tester.pump();

    await _openGuiCommand(tester, container, 'edit.array');
    expect(find.byKey(const Key('array-form-apply')), findsNothing);
    expect(workspace.commandLine.isAwaitingInput, isTrue);
    final dock = find.byKey(const Key('canvas-command-dock'));
    final l10n = AppLocalizations.of(tester.element(dock))!;
    expect(
      tester
          .widget<TextField>(
            find.descendant(of: dock, matching: find.byType(TextField)),
          )
          .decoration
          ?.hintText,
      contains(l10n.selected_count_min(0, 1)),
    );

    tab.session.selection.replace([line.id]);
    await tester.pump();
    await tester.tap(find.byKey(const Key('command-prompt-accept')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('array-form-apply')), findsOneWidget);
    await tester.tap(find.byKey(const Key('array-form-cancel')));
    await tester.pumpAndSettle();
    // Cancelling the form leaves nothing to repeat: the internal selection
    // step must not become the command an empty Enter runs.
    expect(workspace.commandRuns.lastCommandFor(tab.session.id), isNull);
  });

  testWidgets('Edit Layout changes the current paper size in a form', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    expect(
      (await workspace.run('layout.new', args: {'name': 'Sheet'})).isOk,
      isTrue,
    );
    await tester.pump();

    await _openGuiCommand(tester, container, 'layout.update');

    expect(find.byKey(const Key('layout-editor-width')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('layout-editor-width')), '420');
    await tester.enterText(
      find.byKey(const Key('layout-editor-height')),
      '297',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('layout-editor-save')));
    await tester.pumpAndSettle();

    final layout = workspace.active!.document.activeLayout;
    expect(layout.paperWidth, 420);
    expect(layout.paperHeight, 297);
    expect(
      container.read(commandLineNotifierProvider.notifier).activePrompt,
      isNull,
    );
  });

  testWidgets('the New Layer command collects a name and colour', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;

    await _openGuiCommand(tester, container, 'layer.new');
    await tester.enterText(find.byKey(const Key('layer-editor-name')), 'RED');
    await tester.tap(find.byKey(const Key('layer-editor-colour')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('colour-picker-swatch-42')), findsOneWidget);
    await tester.tap(find.byKey(const Key('colour-picker-swatch-42')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('colour-picker-apply')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('layer-editor-save')));
    await tester.pumpAndSettle();

    expect(tab.document.layer('RED')?.color, const CadColor.indexed(42));
    expect(
      container.read(commandLineNotifierProvider.notifier).activePrompt,
      isNull,
    );
  });

  testWidgets('Justify Text picks an alignment from a menu', (tester) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;
    final text = tab.document.addEntity(
      const TextEntity(id: 0, position: Vec2.zero(), content: 'A'),
    );
    tab.session.selection.replace([text.id]);
    await tester.pump();

    await _openGuiCommand(tester, container, 'edit.justifyText');

    await tester.tap(find.byKey(const Key('command-justify-mc')));
    await tester.pumpAndSettle();

    final edited = tab.document.entity(text.id)! as TextEntity;
    expect(edited.hAlign, TextHAlign.center);
    expect(edited.vAlign, TextVAlign.middle);
    expect(
      container.read(commandLineNotifierProvider.notifier).activePrompt,
      isNull,
    );
  });

  testWidgets('Justify Text without a selection asks for objects first', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;
    final text = tab.document.addEntity(
      const TextEntity(id: 0, position: Vec2.zero(), content: 'A'),
    );
    await tester.pump();

    await _openGuiCommand(tester, container, 'edit.justifyText');
    expect(find.byKey(const Key('command-justify-mc')), findsNothing);
    expect(workspace.commandLine.isAwaitingInput, isTrue);

    tab.session.selection.replace([text.id]);
    await tester.pump();
    await tester.tap(find.byKey(const Key('command-prompt-accept')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('command-justify-mc')), findsOneWidget);
    await tester.tap(find.byKey(const Key('command-justify-mc')));
    await tester.pumpAndSettle();
    final edited = tab.document.entity(text.id)! as TextEntity;
    expect(edited.hAlign, TextHAlign.center);
    expect(edited.vAlign, TextVAlign.middle);
  });

  testWidgets('the text style command edits fields in a form', (tester) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;

    await _openGuiCommand(tester, container, 'annot.textstyle');

    expect(find.byKey(const Key('style-choice-Standard')), findsOneWidget);
    await tester.tap(find.byKey(const Key('style-choice-Standard')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('text-style-height')), '5');
    await tester.pump();
    await tester.tap(find.byKey(const Key('text-style-apply')));
    await tester.pumpAndSettle();

    expect(tab.document.textStyles['Standard']!.height, 5);
    expect(
      container.read(commandLineNotifierProvider.notifier).activePrompt,
      isNull,
    );
  });

  testWidgets('the dimension style command edits fields in a form', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;

    await _openGuiCommand(tester, container, 'annot.dimstyle');

    expect(find.byKey(const Key('style-choice-Standard')), findsOneWidget);
    await tester.tap(find.byKey(const Key('style-choice-Standard')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('dim-style-arrow-size')), '4');
    await tester.pump();
    await tester.tap(find.byKey(const Key('dim-style-apply')));
    await tester.pumpAndSettle();

    expect(tab.document.dimStyles['Standard']!.arrowSize, 4);
    expect(
      container.read(commandLineNotifierProvider.notifier).activePrompt,
      isNull,
    );
  });

  testWidgets('block insert previews, places once, then asks for attributes', (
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
      },
    );
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;
    await tester.tap(find.byKey(const Key('activity-blocks')));
    await tester.pump();

    await tester.tap(find.byKey(const Key('block-insert-WIDGET')));
    await tester.pumpAndSettle();

    // The old flow collected attributes before there was anything to place.
    expect(find.byKey(const Key('attribute-editor-dialog')), findsNothing);
    expect(
      container
          .read(commandLineNotifierProvider.notifier)
          .activePrompt
          ?.message,
      contains('insertion point'),
    );

    final canvas = tester.getRect(find.byType(CadCanvas));
    await tester.tapAt(canvas.center);
    await tester.pumpAndSettle();

    final insert = tab.document.entities.whereType<InsertEntity>().singleWhere(
      (entity) => entity.blockName == 'WIDGET',
    );
    expect(insert.attributes['DWGNO'], 'JS.001');
    expect(find.byKey(const Key('attribute-editor-card')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('attribute-edit-DWGNO')),
      'JS.123',
    );
    await tester.tap(find.byKey(const Key('attribute-edit-save')));
    await tester.pumpAndSettle();

    expect(
      (tab.document.entity(insert.id)! as InsertEntity).attributes['DWGNO'],
      'JS.123',
    );
    expect(find.byKey(const Key('attribute-editor-card')), findsNothing);
    expect(
      container.read(commandLineNotifierProvider.notifier).activePrompt,
      isNull,
    );
  });

  testWidgets('block insert Multiple keeps placing until Escape', (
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
      },
    );
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;
    await tester.tap(find.byKey(const Key('activity-blocks')));
    await tester.pump();

    await tester.tap(find.byKey(const Key('block-insert-WIDGET')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Multiple').first);
    await tester.pumpAndSettle();

    final canvas = tester.getRect(find.byType(CadCanvas));
    await tester.tapAt(canvas.center - const Offset(80, 0));
    await tester.pumpAndSettle();
    await tester.tapAt(canvas.center + const Offset(80, 0));
    await tester.pumpAndSettle();
    workspace.cancelActive();
    await tester.pumpAndSettle();

    expect(tab.document.entities.whereType<InsertEntity>(), hasLength(2));
    expect(
      container.read(commandLineNotifierProvider.notifier).activePrompt,
      isNull,
    );
  });
}
