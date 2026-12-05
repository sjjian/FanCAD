import 'package:fancad/fancad.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/workbench.dart';

TextField _filterField(WidgetTester tester, Key key) =>
    tester.widget<TextField>(
      find.descendant(of: find.byKey(key), matching: find.byType(TextField)),
    );

bool _enabled(WidgetTester tester, Key key) =>
    tester.widget<FanCadIconButton>(find.byKey(key)).enabled;

void main() {
  testWidgets('layer filter stays per drawing and Escape does nothing', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    container.read(layoutNotifierProvider.notifier).reveal('layers');
    await tester.pump();

    const filterKey = Key('layers-filter');
    await tester.enterText(
      find.descendant(
        of: find.byKey(filterKey),
        matching: find.byType(TextField),
      ),
      'WALL',
    );
    await tester.pump();

    // Escape belongs to the field: it must not clear the text or cancel the
    // running command.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(_filterField(tester, filterKey).controller!.text, 'WALL');

    final first = workspace.active!;
    workspace.newDocument();
    await tester.pump();
    expect(_filterField(tester, filterKey).controller!.text, isEmpty);

    await tester.enterText(
      find.descendant(
        of: find.byKey(filterKey),
        matching: find.byType(TextField),
      ),
      'SECOND',
    );
    await tester.pump();

    workspace.activateTab(first);
    await tester.pump();
    expect(_filterField(tester, filterKey).controller!.text, 'WALL');
  });

  testWidgets('the blocks header creates an empty block and opens it', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;
    container.read(layoutNotifierProvider.notifier).reveal('blocks');
    await tester.pump();

    final button = tester.widget<FanCadIconButton>(
      find.byKey(const Key('block-new')),
    );
    expect(button.enabled, isTrue);

    await tester.tap(find.byKey(const Key('block-new')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('new-block-dialog')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('new-block-name')), 'FRAME');
    await tester.enterText(
      find.byKey(const Key('new-block-description')),
      'Frame block',
    );
    await tester.tap(find.byKey(const Key('new-block-save')));
    await tester.pumpAndSettle();

    final name = tab.document.editedBlockName;
    expect(name, 'FRAME');
    expect(tab.document.currentBlockName, name);
    expect(tab.document.blocks[name]!.description, 'Frame block');
    expect(tab.document.blocks[name]!.entityIds, isEmpty);
    expect(tab.document.entitiesOf(name!), isEmpty);
    expect(find.byKey(Key('block-row-$name')), findsOneWidget);
  });

  testWidgets('the blocks header ignores the selection and creates empty', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;
    final line = tab.document.addEntity(
      const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(4, 0)),
    );
    tab.session.selection.replace([line.id]);
    await tester.pump();
    container.read(layoutNotifierProvider.notifier).reveal('blocks');
    await tester.pump();

    await tester.tap(find.byKey(const Key('block-new')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('new-block-dialog')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('new-block-name')), 'EMPTY');
    await tester.tap(find.byKey(const Key('new-block-save')));
    await tester.pumpAndSettle();

    final name = tab.document.editedBlockName;
    expect(name, 'EMPTY');
    expect(tab.document.blocks[name]!.entityIds, isEmpty);
    expect(tab.document.entitiesOf(name!), isEmpty);
    expect(tab.document.entity(line.id), isNotNull);
  });

  testWidgets('document panels show no drawing on the start page', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    workspace.openStartTab();
    await tester.pump();

    final layout = container.read(layoutNotifierProvider.notifier);
    for (final view in const ['layers', 'blocks', 'layouts', 'properties']) {
      layout.reveal(view);
      await tester.pump();
      expect(find.text('No drawing open'), findsOneWidget);
      if (view == 'layers') {
        expect(find.byKey(const Key('layers-filter')), findsNothing);
        expect(_enabled(tester, const Key('layer-show-all')), isFalse);
        expect(_enabled(tester, const Key('layer-new')), isFalse);
      }
      if (view == 'blocks') {
        expect(find.byKey(const Key('blocks-filter')), findsNothing);
        expect(_enabled(tester, const Key('block-new')), isFalse);
      }
      if (view == 'layouts') {
        expect(_enabled(tester, const Key('layout-new-tab')), isFalse);
      }
      if (view == 'properties') {
        expect(_enabled(tester, const Key('property-edit-object')), isFalse);
      }
    }
  });

  testWidgets('a new layout can stay in the background', (tester) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    container.read(layoutNotifierProvider.notifier).reveal('layouts');
    await tester.pump();

    await tester.tap(find.byKey(const Key('layout-new-tab')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('layout-editor-make-active')),
        matching: find.byType(Switch),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('layout-editor-save')));
    await tester.pumpAndSettle();

    final document = workspace.active!.document;
    expect(document.activeLayoutName, 'Model');
    expect(document.layouts.any((layout) => layout.name == 'Layout1'), isTrue);
  });

  testWidgets('a row menu separates the dangerous action', (tester) async {
    final container = await pumpWorkbench(tester, document: true);
    container.read(layoutNotifierProvider.notifier).reveal('layers');
    await tester.pump();

    await tester.tap(find.byKey(const Key('layer-more-0')));
    await tester.pumpAndSettle();

    expect(find.byType(PopupMenuDivider), findsOneWidget);
  });

  testWidgets('a layer menu puts edit first', (tester) async {
    final container = await pumpWorkbench(tester, document: true);
    container.read(layoutNotifierProvider.notifier).reveal('layers');
    await tester.pump();

    await tester.tap(find.byKey(const Key('layer-more-0')));
    await tester.pumpAndSettle();

    final editY = tester
        .getTopLeft(find.byKey(const Key('layer-menu-edit')))
        .dy;
    final isolateY = tester.getTopLeft(find.text('Isolate layer')).dy;

    expect(editY, lessThan(isolateY));
  });

  testWidgets('a block menu puts edit first and delete last', (tester) async {
    final container = await pumpWorkbench(
      tester,
      document: true,
      prepare: (container) {
        final document = container
            .read(workspaceNotifierProvider.notifier)
            .active!
            .document;
        document.putBlock(const BlockRecord(name: 'WIDGET'));
        document.addEntity(
          const InsertEntity(id: 0, blockName: 'WIDGET', position: Vec2.zero()),
        );
      },
    );
    container.read(layoutNotifierProvider.notifier).reveal('blocks');
    await tester.pump();

    await tester.tap(find.byKey(const Key('block-more-WIDGET')));
    await tester.pumpAndSettle();

    final editY = tester
        .getTopLeft(find.byKey(const Key('block-menu-info')))
        .dy;
    final selectY = tester.getTopLeft(find.text('Select all references')).dy;
    final deleteY = tester
        .getTopLeft(find.byKey(const Key('block-menu-delete')))
        .dy;

    expect(editY, lessThan(selectY));
    expect(selectY, lessThan(deleteY));
    expect(find.byType(PopupMenuDivider), findsOneWidget);
  });

  testWidgets('the block being edited cannot be deleted from the panel', (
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
            .putBlock(const BlockRecord(name: 'WIDGET'));
      },
    );
    final workspace = container.read(workspaceNotifierProvider.notifier);
    await workspace.run('block.edit', args: {'name': 'WIDGET'});
    container.read(layoutNotifierProvider.notifier).reveal('blocks');
    await tester.pump();

    await tester.tap(find.byKey(const Key('block-more-WIDGET')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Close the block editor first'), findsOneWidget);
  });

  testWidgets('a block row tooltip shows its description', (tester) async {
    final container = await pumpWorkbench(
      tester,
      document: true,
      prepare: (container) {
        container
            .read(workspaceNotifierProvider.notifier)
            .active!
            .document
            .putBlock(
              const BlockRecord(name: 'WIDGET', description: 'Door schedule'),
            );
      },
    );
    container.read(layoutNotifierProvider.notifier).reveal('blocks');
    await tester.pump();

    final tooltip = tester.widget<Tooltip>(
      find.ancestor(
        of: find.byKey(const Key('block-row-WIDGET')),
        matching: find.byType(Tooltip),
      ),
    );
    expect(tooltip.message, contains('Door schedule'));
  });

  testWidgets('an xref info item says why it is disabled', (tester) async {
    final container = await pumpWorkbench(
      tester,
      document: true,
      prepare: (container) {
        container
            .read(workspaceNotifierProvider.notifier)
            .active!
            .document
            .putBlock(const BlockRecord(name: 'XREF1', xrefPath: 'other.dwg'));
      },
    );
    container.read(layoutNotifierProvider.notifier).reveal('blocks');
    await tester.pump();

    await tester.tap(find.byKey(const Key('block-more-XREF1')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Xref info is read-only'), findsOneWidget);
    expect(find.text('Delete block'), findsNothing);
  });

  testWidgets(
    'dismissing a row menu with the mouse does not focus the more button',
    (tester) async {
      final container = await pumpWorkbench(
        tester,
        document: true,
        prepare: (container) {
          container
              .read(workspaceNotifierProvider.notifier)
              .active!
              .document
              .addEntity(
                const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(1, 0)),
                blockName: 'WIDGET',
              );
        },
      );
      container.read(layoutNotifierProvider.notifier).reveal('blocks');
      await tester.pump();

      const moreKey = Key('block-more-WIDGET');
      await tester.tap(find.byKey(moreKey));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(100, 400));
      await tester.pumpAndSettle();

      var focusedOnMore = false;
      FocusManager.instance.primaryFocus?.context?.visitAncestorElements((
        element,
      ) {
        if (element.widget.key == moreKey) {
          focusedOnMore = true;
          return false;
        }
        return true;
      });
      expect(focusedOnMore, isFalse);
    },
  );

  testWidgets('clearing command history asks before dropping the log', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    container.read(commandLineNotifierProvider.notifier).write('history-line');
    await tester.pump();

    await tester.tap(find.byKey(const Key('activity-history')));
    await tester.pump();

    await tester.tap(find.byKey(const Key('history-clear')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('history-clear-dialog')), findsOneWidget);

    await tester.tap(find.byKey(const Key('history-clear-cancel')));
    await tester.pumpAndSettle();
    expect(container.read(commandLineNotifierProvider).lines, isNotEmpty);

    await tester.tap(find.byKey(const Key('history-clear')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('history-clear-confirm')));
    await tester.pumpAndSettle();
    expect(container.read(commandLineNotifierProvider).lines, isEmpty);
  });
}
