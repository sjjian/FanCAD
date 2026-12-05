import 'package:fancad/fancad.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/workbench.dart';

Future<void> _openPaletteCommand(
  WidgetTester tester,
  ProviderContainer container,
  String query,
  String commandId,
) async {
  container.read(commandLineNotifierProvider.notifier).setPaletteOpen(true);
  await tester.pumpAndSettle();
  await tester.enterText(
    find.descendant(
      of: find.byType(CommandPalette),
      matching: find.byType(TextField),
    ),
    query,
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key('palette-command-$commandId')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the Units command opens a unit menu from the palette', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;

    await _openPaletteCommand(tester, container, 'units', 'view.units');

    expect(find.byKey(const Key('command-unit-4')), findsOneWidget);
    await tester.tap(find.byKey(const Key('command-unit-4')));
    await tester.pumpAndSettle();

    expect(tab.document.insUnits, InsUnits.millimeters);
    expect(container.read(commandLineNotifierProvider).prompt, isNull);
  });

  testWidgets('Select by Layer runs from a layer choice, not a prompt', (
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

    await _openPaletteCommand(
      tester,
      container,
      'select by layer',
      'select.byLayer',
    );

    expect(find.byKey(const Key('command-layer-A')), findsOneWidget);
    await tester.tap(find.byKey(const Key('command-layer-A')));
    await tester.pumpAndSettle();

    expect(tab.selection.ids, {onA.id});
    expect(container.read(commandLineNotifierProvider).prompt, isNull);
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

    await _openPaletteCommand(
      tester,
      container,
      'rectangular array',
      'edit.array',
    );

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
    expect(container.read(commandLineNotifierProvider).prompt, isNull);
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

    await _openPaletteCommand(
      tester,
      container,
      'edit layout',
      'layout.update',
    );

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
    expect(container.read(commandLineNotifierProvider).prompt, isNull);
  });

  testWidgets('the New Layer command collects a name and colour', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;

    await _openPaletteCommand(tester, container, 'new layer', 'layer.new');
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
    expect(container.read(commandLineNotifierProvider).prompt, isNull);
  });

  testWidgets('Justify Text picks an alignment from a menu', (tester) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;
    final text = tab.document.addEntity(
      const TextEntity(id: 0, position: Vec2.zero(), content: 'A'),
    );
    tab.session.selection.replace([text.id]);
    await tester.pump();

    await _openPaletteCommand(
      tester,
      container,
      'justify text',
      'edit.justifyText',
    );

    await tester.tap(find.byKey(const Key('command-justify-mc')));
    await tester.pumpAndSettle();

    final edited = tab.document.entity(text.id)! as TextEntity;
    expect(edited.hAlign, TextHAlign.center);
    expect(edited.vAlign, TextVAlign.middle);
    expect(container.read(commandLineNotifierProvider).prompt, isNull);
  });

  testWidgets('the text style command edits fields in a form', (tester) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;

    await _openPaletteCommand(
      tester,
      container,
      'text style',
      'annot.textstyle',
    );

    expect(find.byKey(const Key('style-choice-Standard')), findsOneWidget);
    await tester.tap(find.byKey(const Key('style-choice-Standard')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('text-style-height')), '5');
    await tester.pump();
    await tester.tap(find.byKey(const Key('text-style-apply')));
    await tester.pumpAndSettle();

    expect(tab.document.textStyles['Standard']!.height, 5);
    expect(container.read(commandLineNotifierProvider).prompt, isNull);
  });

  testWidgets('the dimension style command edits fields in a form', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;

    await _openPaletteCommand(
      tester,
      container,
      'dimension style',
      'annot.dimstyle',
    );

    expect(find.byKey(const Key('style-choice-Standard')), findsOneWidget);
    await tester.tap(find.byKey(const Key('style-choice-Standard')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('dim-style-arrow-size')), '4');
    await tester.pump();
    await tester.tap(find.byKey(const Key('dim-style-apply')));
    await tester.pumpAndSettle();

    expect(tab.document.dimStyles['Standard']!.arrowSize, 4);
    expect(container.read(commandLineNotifierProvider).prompt, isNull);
  });

  testWidgets('block insert collects attributes before asking for a point', (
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
    await tester.tap(find.byKey(const Key('activity-blocks')));
    await tester.pump();

    await tester.tap(find.byKey(const Key('block-insert-WIDGET')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('attribute-edit-DWGNO')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('attribute-edit-DWGNO')),
      'JS.123',
    );
    await tester.tap(find.byKey(const Key('attribute-edit-save')));
    await tester.pumpAndSettle();

    expect(
      container.read(commandLineNotifierProvider).prompt?.message,
      contains('insertion point'),
    );
    workspace.cancelActive();
  });
}
