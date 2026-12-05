import 'dart:typed_data';

import 'package:fancad/fancad.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/workbench.dart';

HatchEntity _hatch({EntityProps props = EntityProps.defaults}) => HatchEntity(
  id: 0,
  props: props,
  loops: [
    HatchLoop(
      vertices: Float64List.fromList(const [0, 0, 10, 0, 10, 10, 0, 10]),
    ),
  ],
  patternName: 'ANSI31',
  solid: false,
);

void main() {
  testWidgets('general property rows open menus instead of the command line', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;
    final first = tab.document.addEntity(
      const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(4, 0)),
    );
    final second = tab.document.addEntity(
      const LineEntity(id: 0, start: Vec2(0, 1), end: Vec2(4, 1)),
    );
    tab.session.selection.replace([first.id, second.id]);
    await tester.pump();

    expect(find.byKey(const Key('property-layer')), findsOneWidget);
    expect(find.byKey(const Key('property-colour')), findsOneWidget);
    expect(find.byKey(const Key('property-line-type')), findsOneWidget);
    expect(find.byKey(const Key('property-lineweight')), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right), findsNWidgets(4));
    expect(find.byKey(const Key('property-edit-object')), findsNothing);

    await tester.tap(find.byKey(const Key('property-colour')));
    await tester.pumpAndSettle();

    expect(container.read(commandLineNotifierProvider).prompt, isNull);
    expect(find.byKey(const Key('property-colour-1')), findsOneWidget);
    expect(find.byKey(const Key('property-colour-more')), findsOneWidget);

    await tester.tap(find.byKey(const Key('property-colour-1')));
    await tester.pumpAndSettle();

    expect(
      tab.document.entity(first.id)!.props.color,
      const CadColor.indexed(1),
    );
    expect(
      tab.document.entity(second.id)!.props.color,
      const CadColor.indexed(1),
    );
    expect(container.read(commandLineNotifierProvider).prompt, isNull);
    expect(tab.selection.ids, containsAll([first.id, second.id]));
    expect(tab.history.depth, 1);
  });

  testWidgets('a locked layer stays inspectable but its rows are read-only', (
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

    expect(find.byKey(const Key('property-edit-object')), findsNothing);
    for (final key in const [
      'property-layer',
      'property-colour',
      'property-line-type',
      'property-lineweight',
    ]) {
      final row = find.byKey(Key(key));
      expect(row, findsOneWidget);
      expect(
        find.descendant(of: row, matching: find.byIcon(Icons.lock_outline)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: row, matching: find.byIcon(Icons.chevron_right)),
        findsNothing,
      );
    }

    await tester.tap(find.byKey(const Key('property-colour')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('property-colour-1')), findsNothing);
    expect(container.read(commandLineNotifierProvider).prompt, isNull);
    expect(tab.document.entity(line.id)!.props.color, CadColor.byLayer());
  });

  testWidgets('a mixed selection on a locked layer is read-only as a group', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;
    tab.document.putLayer(const LayerDef(name: 'LOCK', locked: true));
    final locked = tab.document.addEntity(
      const LineEntity(
        id: 0,
        props: EntityProps(layer: 'LOCK'),
        start: Vec2.zero(),
        end: Vec2(4, 0),
      ),
    );
    final free = tab.document.addEntity(
      const LineEntity(id: 0, start: Vec2(0, 1), end: Vec2(4, 1)),
    );
    tab.session.selection.replace([locked.id, free.id]);
    await tester.pump();

    expect(
      find.descendant(
        of: find.byKey(const Key('property-colour')),
        matching: find.byIcon(Icons.lock_outline),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('property-colour')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('property-colour-1')), findsNothing);
    expect(tab.document.entity(free.id)!.props.color, CadColor.byLayer());
  });

  testWidgets('layer and lineweight menus apply to the whole selection', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;
    tab.document.putLayer(const LayerDef(name: 'A'));
    final first = tab.document.addEntity(
      const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(4, 0)),
    );
    final second = tab.document.addEntity(
      const LineEntity(id: 0, start: Vec2(0, 1), end: Vec2(4, 1)),
    );
    tab.session.selection.replace([first.id, second.id]);
    await tester.pump();

    await tester.tap(find.byKey(const Key('property-layer')));
    await tester.pumpAndSettle();
    final row = tester.getRect(find.byKey(const Key('property-layer')));
    final option = tester.getRect(find.byKey(const Key('property-layer-A')));
    expect(option.left, greaterThanOrEqualTo(row.right));
    expect(option.top, greaterThanOrEqualTo(row.top));
    final popup = tester.widget<Material>(
      find
          .ancestor(
            of: find.byKey(const Key('property-layer-A')),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(
      popup.color,
      tester.element(find.byKey(const Key('property-layer-A'))).tokens.surface,
    );
    await tester.tap(find.byKey(const Key('property-layer-A')));
    await tester.pumpAndSettle();

    expect(tab.document.entity(first.id)!.props.layer, 'A');
    expect(tab.document.entity(second.id)!.props.layer, 'A');
    expect(container.read(commandLineNotifierProvider).prompt, isNull);
    expect(container.read(layoutNotifierProvider).sidebarView, 'properties');
    expect(tab.selection.ids, containsAll([first.id, second.id]));
    expect(find.byKey(const Key('property-layer')), findsOneWidget);

    await tester.tap(find.byKey(const Key('property-lineweight')));
    await tester.pumpAndSettle();
    final lineWeightRow = tester.getRect(
      find.byKey(const Key('property-lineweight')),
    );
    expect(
      tester.getRect(find.byKey(const Key('property-lineweight-25'))).left,
      greaterThanOrEqualTo(lineWeightRow.right),
    );
    await tester.tap(find.byKey(const Key('property-lineweight-25')));
    await tester.pumpAndSettle();

    expect(tab.document.entity(first.id)!.props.lineWeight, 25);
    expect(tab.document.entity(second.id)!.props.lineWeight, 25);
    expect(container.read(commandLineNotifierProvider).prompt, isNull);

    expect(tab.session.undo(), isTrue);
    expect(tab.document.entity(first.id)!.props.lineWeight, LineWeight.byLayer);
    expect(tab.session.undo(), isTrue);
    expect(tab.document.entity(first.id)!.props.layer, '0');
  });

  testWidgets('a long linetype list gets a search field', (tester) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;
    for (var index = 1; index <= 12; index++) {
      tab.document.putLineType(LineTypeDef(name: 'CUSTOM$index'));
    }
    final line = tab.document.addEntity(
      const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(4, 0)),
    );
    tab.session.selection.replace([line.id]);
    await tester.pump();

    await tester.tap(find.byKey(const Key('property-line-type')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('property-menu-search')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('property-menu-search')),
      'CUSTOM12',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('property-line-type-CUSTOM12')));
    await tester.pumpAndSettle();

    expect(tab.document.entity(line.id)!.props.lineType, 'CUSTOM12');
    expect(container.read(commandLineNotifierProvider).prompt, isNull);
  });

  testWidgets('a built-in linetype is selected from the row menu', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;
    final line = tab.document.addEntity(
      const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(4, 0)),
    );
    tab.session.selection.replace([line.id]);
    await tester.pump();

    await tester.tap(find.byKey(const Key('property-line-type')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('property-line-type-DASHED')), findsOneWidget);

    await tester.tap(find.byKey(const Key('property-line-type-DASHED')));
    await tester.pumpAndSettle();

    expect(tab.document.entity(line.id)!.props.lineType, 'DASHED');
    expect(tab.document.lineTypes.containsKey('DASHED'), isTrue);
    expect(container.read(commandLineNotifierProvider).prompt, isNull);
  });

  testWidgets('text geometry is read-only and the header opens the editor', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;
    final text = tab.document.addEntity(
      const TextEntity(id: 0, position: Vec2.zero(), content: 'OLD'),
    );
    tab.session.selection.replace([text.id]);
    await tester.pump();

    // Geometry rows copy instead of editing now.
    await tester.tap(find.byKey(const Key('property-text-contents')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('text-edit-field')), findsNothing);

    await tester.tap(find.byKey(const Key('property-edit-object')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('text-edit-field')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('text-edit-field')), 'NEW');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect((tab.document.entity(text.id)! as TextEntity).content, 'NEW');
    expect(tab.selection.ids, {text.id});
    expect(container.read(commandLineNotifierProvider).prompt, isNull);
  });

  testWidgets('an attribute definition row is read-only in the panel', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;
    final definition = tab.document.addEntity(
      const AttdefEntity(
        id: 0,
        position: Vec2.zero(),
        tag: 'DWGNO',
        defaultValue: 'JS.001',
      ),
    );
    tab.session.selection.replace([definition.id]);
    await tester.pump();

    await tester.tap(find.byKey(const Key('property-attdef-default')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('text-edit-field')), findsNothing);
    expect(
      (tab.document.entity(definition.id)! as AttdefEntity).defaultValue,
      'JS.001',
    );
    expect(container.read(commandLineNotifierProvider).prompt, isNull);
  });

  testWidgets('an attribute definition opens its own editor', (tester) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;
    final definition = tab.document.addEntity(
      const AttdefEntity(
        id: 0,
        position: Vec2.zero(),
        tag: 'DWGNO',
        prompt: 'Drawing number',
        defaultValue: 'JS.001',
      ),
    );
    tab.session.selection.replace([definition.id]);
    await tester.pump();

    await tester.tap(find.byKey(const Key('property-edit-object')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('attdef-edit-tag')), findsOneWidget);
    expect(find.byKey(const Key('attdef-definition-panel')), findsOneWidget);
    expect(find.byKey(const Key('text-edit-field')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('attdef-edit-tag')), 'PARTNO');
    await tester.enterText(find.byKey(const Key('text-edit-field')), 'JS.002');
    await tester.tap(find.byKey(const Key('attdef-edit-apply')));
    await tester.pumpAndSettle();

    final edited = tab.document.entity(definition.id)! as AttdefEntity;
    expect(edited.tag, 'PARTNO');
    expect(edited.defaultValue, 'JS.002');
    expect(tab.selection.ids, {definition.id});
    expect(container.read(commandLineNotifierProvider).prompt, isNull);
  });

  testWidgets('an insert attribute row is read-only in the panel', (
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

    final row = find.byKey(const Key('property-insert-attr-DWGNO'));
    expect(row, findsOneWidget);
    expect(
      find.descendant(of: row, matching: find.byIcon(Icons.chevron_right)),
      findsNothing,
    );

    await tester.tap(row);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('text-edit-field')), findsNothing);
    expect(find.byKey(const Key('attribute-edit-DWGNO')), findsNothing);
    expect(
      (tab.document.entity(insert.id)! as InsertEntity).attributes['DWGNO'],
      'JS.014',
    );
    expect(tab.selection.ids, {insert.id});
    expect(container.read(commandLineNotifierProvider).prompt, isNull);
  });

  testWidgets('a locked insert keeps its attribute rows read-only', (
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
        document.putLayer(const LayerDef(name: 'LOCK', locked: true));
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
            props: EntityProps(layer: 'LOCK'),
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

    expect(find.byKey(const Key('property-edit-object')), findsNothing);
    final row = find.byKey(const Key('property-insert-attr-DWGNO'));
    expect(
      find.descendant(of: row, matching: find.byIcon(Icons.lock_outline)),
      findsOneWidget,
    );

    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(
      (tab.document.entity(insert.id)! as InsertEntity).attributes['DWGNO'],
      'JS.014',
    );
    expect(container.read(commandLineNotifierProvider).prompt, isNull);
  });

  testWidgets('an insert header edit opens the attribute window', (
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

    expect(find.byKey(const Key('property-edit-object')), findsOneWidget);
    await tester.tap(find.byKey(const Key('property-edit-object')));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    final card = find.byKey(const Key('attribute-editor-card'));
    expect(card, findsOneWidget);
    expect(
      find.descendant(
        of: card,
        matching: find.text(
          'Edit INSERT#${insert.id.toRadixString(16).toUpperCase()}',
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.text('WIDGET')),
      findsNothing,
    );
    expect(find.byKey(const Key('attribute-edit-DWGNO')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('attribute-edit-DWGNO')),
      'JS.099',
    );
    await tester.tap(find.byKey(const Key('attribute-edit-save')));
    await tester.pumpAndSettle();

    final edited = tab.document.entity(insert.id)! as InsertEntity;
    expect(edited.attributes['DWGNO'], 'JS.099');
    expect(tab.selection.ids, {insert.id});
    expect(container.read(commandLineNotifierProvider).prompt, isNull);
  });

  testWidgets('escape closes the insert attribute window without saving', (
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

    await tester.tap(find.byKey(const Key('property-edit-object')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('attribute-editor-card')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('attribute-edit-DWGNO')),
      'JS.099',
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('attribute-editor-card')), findsNothing);
    expect(
      (tab.document.entity(insert.id)! as InsertEntity).attributes['DWGNO'],
      'JS.014',
    );
    expect(container.read(commandLineNotifierProvider).prompt, isNull);
  });

  testWidgets('a hatch header edit changes pattern and scale', (tester) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;
    final hatch = tab.document.addEntity(_hatch());
    tab.session.selection.replace([hatch.id]);
    await tester.pump();

    expect(find.byKey(const Key('property-edit-object')), findsOneWidget);
    await tester.tap(find.byKey(const Key('property-edit-object')));
    await tester.pumpAndSettle();

    final card = find.byKey(const Key('hatch-editor-card'));
    expect(card, findsOneWidget);
    expect(
      find.descendant(
        of: card,
        matching: find.text(
          'Edit HATCH#${hatch.id.toRadixString(16).toUpperCase()}',
        ),
      ),
      findsOneWidget,
    );

    await tester.enterText(find.byKey(const Key('hatch-scale')), '2.5');
    await tester.tap(find.byKey(const Key('hatch-pattern')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('hatch-pattern-ANSI37')));
    await tester.pumpAndSettle();

    // Both fields are already on the canvas before Save.
    final preview = tab.document.entity(hatch.id)! as HatchEntity;
    expect(preview.patternName, 'ANSI37');
    expect(preview.patternScale, 2.5);

    await tester.tap(find.byKey(const Key('hatch-edit-save')));
    await tester.pumpAndSettle();

    final edited = tab.document.entity(hatch.id)! as HatchEntity;
    expect(edited.patternName, 'ANSI37');
    expect(edited.patternScale, 2.5);
    expect(find.byKey(const Key('hatch-editor-card')), findsNothing);
    expect(container.read(commandLineNotifierProvider).prompt, isNull);

    await container.read(workspaceNotifierProvider.notifier).run('edit.undo');
    final restored = tab.document.entity(hatch.id)! as HatchEntity;
    expect(restored.patternName, 'ANSI31');
    expect(restored.patternScale, 1);
  });

  testWidgets('escape closes the hatch editor without saving', (tester) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;
    final hatch = tab.document.addEntity(_hatch());
    tab.session.selection.replace([hatch.id]);
    await tester.pump();

    await tester.tap(find.byKey(const Key('property-edit-object')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('hatch-editor-card')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('hatch-scale')), '3');
    await tester.pump();
    expect((tab.document.entity(hatch.id)! as HatchEntity).patternScale, 3);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('hatch-editor-card')), findsNothing);
    expect((tab.document.entity(hatch.id)! as HatchEntity).patternScale, 1);
    expect(container.read(commandLineNotifierProvider).prompt, isNull);
  });

  testWidgets('typing in the hatch editor does not reach the command line', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;
    final hatch = tab.document.addEntity(_hatch());
    tab.session.selection.replace([hatch.id]);
    await tester.pump();

    await tester.tap(find.byKey(const Key('property-edit-object')));
    await tester.pumpAndSettle();

    final scale = find.byKey(const Key('hatch-scale'));
    await tester.tap(scale);
    await tester.pump();
    final editable = find.descendant(
      of: scale,
      matching: find.byType(EditableText),
    );
    expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
    await tester.pump();

    final commandFields = find.descendant(
      of: find.byKey(const Key('canvas-hud')),
      matching: find.byType(EditableText),
    );
    expect(
      tester
          .widgetList<EditableText>(commandFields)
          .map((field) => field.controller.text),
      everyElement(isEmpty),
    );
  });

  testWidgets('clicking the angle field moves the focus ring off scale', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;
    final hatch = tab.document.addEntity(_hatch());
    tab.session.selection.replace([hatch.id]);
    await tester.pump();

    await tester.tap(find.byKey(const Key('property-edit-object')));
    await tester.pumpAndSettle();

    final scale = find.byKey(const Key('hatch-scale'));
    final angle = find.byKey(const Key('hatch-angle'));
    Color borderOf(Finder field) {
      final box = tester.widget<AnimatedContainer>(
        find.descendant(of: field, matching: find.byType(AnimatedContainer)),
      );
      final border = (box.decoration! as BoxDecoration).border! as Border;
      return border.top.color;
    }

    EditableText editableOf(Finder field) => tester.widget<EditableText>(
      find.descendant(of: field, matching: find.byType(EditableText)),
    );

    await tester.tap(scale);
    await tester.pumpAndSettle();
    expect(editableOf(scale).focusNode.hasFocus, isTrue);
    final focusedBorder = borderOf(scale);
    final idleBorder = borderOf(angle);
    expect(focusedBorder, isNot(idleBorder));

    await tester.tap(angle);
    await tester.pumpAndSettle();
    expect(editableOf(angle).focusNode.hasFocus, isTrue);
    expect(editableOf(scale).focusNode.hasFocus, isFalse);
    expect(borderOf(angle), focusedBorder);
    expect(borderOf(scale), idleBorder);
  });

  testWidgets('a locked hatch hides the header edit action', (tester) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;
    tab.document.putLayer(const LayerDef(name: 'LOCK', locked: true));
    final hatch = tab.document.addEntity(
      _hatch(props: const EntityProps(layer: 'LOCK')),
    );
    tab.session.selection.replace([hatch.id]);
    await tester.pump();

    expect(find.byKey(const Key('property-edit-object')), findsNothing);
    expect(find.byKey(const Key('hatch-editor-card')), findsNothing);
  });

  testWidgets('more colours accepts a true colour without the command line', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final tab = container.read(workspaceNotifierProvider.notifier).active!;
    final line = tab.document.addEntity(
      const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(4, 0)),
    );
    tab.session.selection.replace([line.id]);
    await tester.pump();

    await tester.tap(find.byKey(const Key('property-colour')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('property-colour-more')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('colour-picker-apply')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('colour-picker-hex')), '#NOPE');
    await tester.pump();
    expect(find.text('Enter a colour as #RRGGBB.'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('colour-picker-apply')))
          .onPressed,
      isNull,
    );

    await tester.enterText(
      find.byKey(const Key('colour-picker-hex')),
      '#12AB34',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('colour-picker-apply')));
    await tester.pumpAndSettle();

    expect(
      tab.document.entity(line.id)!.props.color,
      const CadColor.rgb(0x12AB34),
    );
    expect(container.read(commandLineNotifierProvider).prompt, isNull);

    await tester.tap(find.byKey(const Key('property-colour')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('property-colour-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('colour-picker-swatch-42')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('colour-picker-apply')));
    await tester.pumpAndSettle();

    expect(
      tab.document.entity(line.id)!.props.color,
      const CadColor.indexed(42),
    );
    expect(container.read(commandLineNotifierProvider).prompt, isNull);
  });
}
