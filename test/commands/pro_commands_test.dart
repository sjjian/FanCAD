import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fancad/commands/pro/export.dart';
import 'package:fancad/fancad.dart';
import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_test/fancad_test.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/workspace.dart';

late Headless app;

CadDocument get document => app.document;

Workspace get workspace => app.workspace;

Future<CommandResult> run(String id, [Map<String, Object?> args = const {}]) =>
    app.run(id, args);

Future<int> drawLine(double x1, double y1, double x2, double y2) =>
    app.drawLine(x1, y1, x2, y2);

void approveAll() {
  final subscription = workspace.approvals.listen(
    (request) => request.approve(),
  );
  addTearDown(subscription.cancel);
}

Future<void> writeDxf(String path, CadDocument document) {
  return const DrawingFileService().save(path, document);
}

void main() {
  setUp(() {
    app = Headless();
  });

  group('layouts', () {
    test(
      'layout.update makeActive switches to a paper tab and frames the sheet',
      () async {
        document.addLayout(
          const Layout(name: 'Layout1', blockName: '*Paper_Space', tabOrder: 1),
        );

        final result = await run('layout.update', {
          'name': 'Layout1',
          'makeActive': true,
        });

        expect(result.status, CommandStatus.ok, reason: result.message);
        expect(document.activeLayoutName, 'Layout1');
        expect(document.activeLayout.isModelSpace, isFalse);
        expect(document.extents.width, closeTo(297, 1e-9));
      },
    );

    test('makeActive switches a layout without an undo entry', () async {
      document.addLayout(
        const Layout(name: 'Layout1', blockName: '*Paper_Space', tabOrder: 1),
      );
      final depth = workspace.active!.session.history.depth;

      final result = await run('layout.update', {
        'name': 'Layout1',
        'makeActive': true,
      });

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(document.activeLayoutName, 'Layout1');
      expect(workspace.active!.session.history.depth, depth);
    });

    test('new layout opens a paper tab and frames the sheet', () async {
      final result = await run('layout.new');

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(document.activeLayoutName, 'Layout1');
      expect(document.activeLayout.isModelSpace, isFalse);
      expect(document.activeLayout.blockName, '*Paper_Space');
      expect(document.extents.width, closeTo(297, 1e-9));
      expect(document.extents.height, closeTo(210, 1e-9));

      await run('edit.undo');
      expect(document.activeLayoutName, 'Model');
      expect(document.layouts, hasLength(1));
    });

    test('new layout accepts a name and a sheet size', () async {
      final result = await run('layout.new', {
        'name': 'A3',
        'width': 420,
        'height': 297,
      });

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(document.activeLayoutName, 'A3');
      expect(document.activeLayout.paperWidth, closeTo(420, 1e-9));
      expect(document.activeLayout.paperHeight, closeTo(297, 1e-9));
    });

    test('new layout can stay in the background', () async {
      final before = document.activeLayoutName;
      final result = await run('layout.new', {
        'name': 'Background',
        'makeActive': false,
      });

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(document.layouts.any((item) => item.name == 'Background'), isTrue);
      expect(document.activeLayoutName, before);
    });

    test('new layout refuses a duplicate name', () async {
      await run('layout.new');
      final result = await run('layout.new', {'name': 'Layout1'});

      expect(result.status, CommandStatus.failed);
      expect(
        document.layouts.where((item) => !item.isModelSpace),
        hasLength(1),
      );
    });

    test('delete layout removes the current paper tab', () async {
      approveAll();
      await run('layout.new');
      final result = await run('layout.delete');

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(document.activeLayoutName, 'Model');
      expect(document.layouts.where((item) => !item.isModelSpace), isEmpty);

      await run('edit.undo');
      expect(document.activeLayoutName, 'Layout1');
    });

    test(
      'copy layout duplicates the sheet, viewports and paper entities',
      () async {
        await run('layout.new');
        await run('layout.update', {'width': 420, 'height': 297});
        await run('layout.mview', {
          'corner1': [10, 10],
          'corner2': [200, 150],
          'scale': 1,
        });
        await drawLine(10, 10, 40, 10);
        expect(document.entitiesOf('*Paper_Space'), hasLength(1));

        final result = await run('layout.copy');

        expect(result.status, CommandStatus.ok, reason: result.message);
        expect(document.activeLayoutName, 'Layout2');
        expect(document.activeLayout.paperWidth, closeTo(420, 1e-9));
        expect(document.activeLayout.paperHeight, closeTo(297, 1e-9));
        expect(document.activeLayout.blockName, '*Paper_Space0');
        expect(document.activeLayout.viewports, hasLength(1));
        expect(
          document.activeLayout.viewports.single.paperBounds,
          const Bounds2(10, 10, 200, 150),
        );
        expect(document.entitiesOf('*Paper_Space0'), hasLength(1));
        expect(document.entitiesOf('*Paper_Space'), hasLength(1));
        expect(
          document.entitiesOf('*Paper_Space').single.id,
          isNot(document.entitiesOf('*Paper_Space0').single.id),
        );

        await run('edit.undo');
        expect(document.activeLayoutName, 'Layout1');
        expect(document.layouts.any((item) => item.name == 'Layout2'), isFalse);
        expect(document.blocks.containsKey('*Paper_Space0'), isFalse);
      },
    );

    test('copy layout refuses the model tab', () async {
      final result = await run('layout.copy', {'name': 'Model'});
      expect(result.status, CommandStatus.failed);
      expect(document.layouts, hasLength(1));
    });

    test('rename layout keeps the sheet and paper entities', () async {
      await run('layout.new');
      await run('layout.update', {'width': 420, 'height': 297});
      await run('layout.mview', {
        'corner1': [10, 10],
        'corner2': [200, 150],
        'scale': 1,
      });
      await drawLine(10, 10, 40, 10);

      final result = await run('layout.update', {'newName': 'Title'});

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(document.activeLayoutName, 'Title');
      expect(document.layouts.any((item) => item.name == 'Layout1'), isFalse);
      expect(document.activeLayout.blockName, '*Paper_Space');
      expect(document.activeLayout.paperWidth, closeTo(420, 1e-9));
      expect(document.activeLayout.viewports, hasLength(1));
      expect(document.entitiesOf('*Paper_Space'), hasLength(1));

      await run('edit.undo');
      expect(document.activeLayoutName, 'Layout1');
      expect(document.layouts.any((item) => item.name == 'Title'), isFalse);
      expect(document.entitiesOf('*Paper_Space'), hasLength(1));
    });

    test('renaming a layout leaves the camera alone', () async {
      await run('layout.new');
      final tab = workspace.active!;
      tab.viewport.setSize(const ui.Size(800, 600), 1);
      tab.viewport.zoomTo(
        Bounds2.fromCorners(const Vec2(0, 0), const Vec2(5, 5)),
      );
      final scale = tab.viewport.viewport.scale;
      final center = tab.viewport.viewport.center;

      final result = await run('layout.update', {'newName': 'Renamed'});

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(tab.viewport.viewport.scale, scale);
      expect(tab.viewport.viewport.center, center);
    });

    test('rename layout refuses the model tab', () async {
      final result = await run('layout.update', {
        'name': 'Model',
        'newName': 'World',
      });
      expect(result.status, CommandStatus.failed);
      expect(document.activeLayoutName, 'Model');
    });

    test('order layout moves a paper tab and keeps Model first', () async {
      await run('layout.new');
      await run('layout.new');
      await run('layout.new');
      expect(
        [for (final layout in document.layouts) layout.name],
        ['Model', 'Layout1', 'Layout2', 'Layout3'],
      );

      final result = await run('layout.order', {'name': 'Layout3', 'index': 0});

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(
        [for (final layout in document.layouts) layout.name],
        ['Model', 'Layout3', 'Layout1', 'Layout2'],
      );
      expect(
        [for (final layout in document.layouts) layout.tabOrder],
        [0, 1, 2, 3],
      );

      await run('edit.undo');
      expect(
        [for (final layout in document.layouts) layout.name],
        ['Model', 'Layout1', 'Layout2', 'Layout3'],
      );
    });

    test('order layout can insert before or after another paper tab', () async {
      await run('layout.new');
      await run('layout.new');
      await run('layout.new');

      final before = await run('layout.order', {
        'name': 'Layout3',
        'before': 'Layout2',
      });
      expect(before.status, CommandStatus.ok, reason: before.message);
      expect(
        [for (final layout in document.layouts) layout.name],
        ['Model', 'Layout1', 'Layout3', 'Layout2'],
      );

      final after = await run('layout.order', {
        'name': 'Layout1',
        'after': 'Layout2',
      });
      expect(after.status, CommandStatus.ok, reason: after.message);
      expect(
        [for (final layout in document.layouts) layout.name],
        ['Model', 'Layout3', 'Layout2', 'Layout1'],
      );
    });

    test('order layout refuses Model', () async {
      await run('layout.new');
      final result = await run('layout.order', {'name': 'Model', 'index': 0});
      expect(result.status, CommandStatus.failed);
      expect(
        [for (final layout in document.layouts) layout.name],
        ['Model', 'Layout1'],
      );
    });

    test('rename layout refuses a duplicate name', () async {
      await run('layout.new');
      await run('layout.new');
      final result = await run('layout.update', {
        'name': 'Layout1',
        'newName': 'Layout2',
      });
      expect(result.status, CommandStatus.failed);
      expect(document.layouts.any((item) => item.name == 'Layout1'), isTrue);
    });

    test('copy layout refuses a duplicate name', () async {
      await run('layout.new');
      await run('layout.new');
      final result = await run('layout.copy', {
        'name': 'Layout1',
        'to': 'Layout2',
      });
      expect(result.status, CommandStatus.failed);
    });

    test('delete layout erases paper-space entities', () async {
      approveAll();
      await run('layout.new');
      await drawLine(10, 10, 40, 10);
      expect(document.entitiesOf('*Paper_Space'), hasLength(1));

      final result = await run('layout.delete', {'name': 'Layout1'});

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(document.entitiesOf('*Paper_Space'), isEmpty);
      expect(document.layouts.any((item) => item.name == 'Layout1'), isFalse);
    });

    test('layout.update changes the current sheet size', () async {
      await run('layout.new');
      final result = await run('layout.update', {'width': 420, 'height': 297});

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(document.activeLayout.paperWidth, closeTo(420, 1e-9));
      expect(document.activeLayout.paperHeight, closeTo(297, 1e-9));
      expect(document.extents.width, closeTo(420, 1e-9));

      await run('edit.undo');
      expect(document.activeLayout.paperWidth, closeTo(297, 1e-9));
      expect(document.activeLayout.paperHeight, closeTo(210, 1e-9));
    });

    test('layout.update stores a plot rotation', () async {
      await run('layout.new');
      final result = await run('layout.update', {
        'width': 297,
        'height': 210,
        'rotation': 90,
      });

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(document.activeLayout.plotRotation, 90);

      await run('edit.undo');
      expect(document.activeLayout.plotRotation, 0);
    });

    test('layout.update stores a plot window', () async {
      await run('layout.new');
      final result = await run('layout.update', {
        'width': 297,
        'height': 210,
        'corner1': [10, 20],
        'corner2': [110, 80],
      });

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(document.activeLayout.plotWindow, const Bounds2(10, 20, 110, 80));

      await run('edit.undo');
      expect(document.activeLayout.plotWindow, isNull);
    });

    test('layout.update stores plot scale, fit and offset', () async {
      await run('layout.new');
      final result = await run('layout.update', {
        'width': 297,
        'height': 210,
        'scale': 0.5,
        'offset': [10, 20],
      });

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(document.activeLayout.plotScale, closeTo(0.5, 1e-9));
      expect(document.activeLayout.plotOffsetX, closeTo(10, 1e-9));
      expect(document.activeLayout.plotOffsetY, closeTo(20, 1e-9));
      expect(document.activeLayout.plotFit, isFalse);

      final fitted = await run('layout.update', {
        'width': 297,
        'height': 210,
        'fit': true,
      });
      expect(fitted.status, CommandStatus.ok, reason: fitted.message);
      expect(document.activeLayout.plotFit, isTrue);
    });

    test('layout.update refuses page setup on Model', () async {
      final result = await run('layout.update', {
        'name': 'Model',
        'width': 420,
        'height': 297,
      });

      expect(result.status, CommandStatus.failed);
    });

    test('delete layout refuses Model', () async {
      final result = await run('layout.delete', {'name': 'Model'});

      expect(result.status, CommandStatus.failed);
      expect(document.layouts, hasLength(1));
    });

    test('mview works on a layout created by layout.new', () async {
      await drawLine(0, 0, 80, 0);
      await run('layout.new');
      final result = await run('layout.mview', {
        'corner1': [10, 10],
        'corner2': [200, 150],
      });

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(document.activeLayout.viewports, hasLength(1));
    });

    test('mview refuses the model tab', () async {
      final result = await run('layout.mview', {
        'corner1': [10, 10],
        'corner2': [200, 150],
      });

      expect(result.status, CommandStatus.failed);
      expect(document.activeLayout.viewports, isEmpty);
    });

    test('mview cuts a window that frames the model', () async {
      await drawLine(0, 0, 80, 0);
      document.addLayout(
        const Layout(name: 'Layout1', blockName: '*Paper_Space', tabOrder: 1),
      );
      await run('layout.update', {'name': 'Layout1', 'makeActive': true});

      final result = await run('layout.mview', {
        'corner1': [10, 10],
        'corner2': [200, 150],
      });

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(document.activeLayout.viewports, hasLength(1));
      final viewport = document.activeLayout.viewports.single;
      expect(viewport.paperBounds, const Bounds2(10, 10, 200, 150));
      expect(viewport.modelCenter.x, closeTo(40, 1e-9));
      expect(viewport.scale, closeTo(190 / 80, 1e-9));

      await run('edit.undo');
      expect(document.activeLayout.viewports, isEmpty);
    });

    test('vpscale changes the only viewport on the sheet', () async {
      await run('layout.new');
      await run('layout.mview', {
        'corner1': [10, 10],
        'corner2': [200, 150],
        'scale': 1,
      });

      final result = await run('layout.vpscale', {'scale': 0.5});

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(document.activeLayout.viewports.single.scale, closeTo(0.5, 1e-9));

      await run('edit.undo');
      expect(document.activeLayout.viewports.single.scale, closeTo(1, 1e-9));
    });

    test('vpscale fit frames the model again', () async {
      await drawLine(0, 0, 80, 0);
      await run('layout.new');
      await run('layout.mview', {
        'corner1': [10, 10],
        'corner2': [200, 150],
        'scale': 1,
      });

      final result = await run('layout.vpscale', {'fit': true});

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(
        document.activeLayout.viewports.single.scale,
        closeTo(190 / 80, 1e-9),
      );
      expect(
        document.activeLayout.viewports.single.modelCenter.x,
        closeTo(40, 1e-9),
      );
    });

    test('vpscale refuses a locked viewport', () async {
      await run('layout.new');
      final layout = document.activeLayout;
      document.addLayout(
        layout.copyWith(
          viewports: const [
            PaperViewport(
              paperBounds: Bounds2(10, 10, 200, 150),
              modelCenter: Vec2.zero(),
              scale: 1,
              locked: true,
            ),
          ],
        ),
      );

      final result = await run('layout.vpscale', {'scale': 0.25});

      expect(result.status, CommandStatus.failed);
      expect(document.activeLayout.viewports.single.scale, closeTo(1, 1e-9));
    });

    test('vpscale refuses the model tab', () async {
      final result = await run('layout.vpscale', {'scale': 1});
      expect(result.status, CommandStatus.failed);
    });

    test('vplock toggles the only viewport and blocks vpscale', () async {
      await run('layout.new');
      await run('layout.mview', {
        'corner1': [10, 10],
        'corner2': [200, 150],
        'scale': 1,
      });

      final locked = await run('layout.vplock');
      expect(locked.status, CommandStatus.ok, reason: locked.message);
      expect(document.activeLayout.viewports.single.locked, isTrue);

      final refused = await run('layout.vpscale', {'scale': 0.25});
      expect(refused.status, CommandStatus.failed);
      expect(document.activeLayout.viewports.single.scale, closeTo(1, 1e-9));

      final unlocked = await run('layout.vplock', {'locked': false});
      expect(unlocked.status, CommandStatus.ok, reason: unlocked.message);
      expect(document.activeLayout.viewports.single.locked, isFalse);

      final scaled = await run('layout.vpscale', {'scale': 0.25});
      expect(scaled.status, CommandStatus.ok, reason: scaled.message);
      expect(document.activeLayout.viewports.single.scale, closeTo(0.25, 1e-9));

      await run('edit.undo');
      await run('edit.undo');
      expect(document.activeLayout.viewports.single.locked, isTrue);
    });

    test('vplock refuses the model tab', () async {
      final result = await run('layout.vplock', {'locked': true});
      expect(result.status, CommandStatus.failed);
    });

    test(
      'vpon toggles the only viewport and refuses vpmax while off',
      () async {
        await run('layout.new');
        await run('layout.mview', {
          'corner1': [10, 10],
          'corner2': [200, 150],
          'scale': 1,
        });

        final off = await run('layout.vpon');
        expect(off.status, CommandStatus.ok, reason: off.message);
        expect(document.activeLayout.viewports.single.isOn, isFalse);

        final refused = await run('layout.vpmax');
        expect(refused.status, CommandStatus.failed);
        expect(document.activeLayout.isModelSpace, isFalse);

        final on = await run('layout.vpon', {'on': true});
        expect(on.status, CommandStatus.ok, reason: on.message);
        expect(document.activeLayout.viewports.single.isOn, isTrue);

        await run('edit.undo');
        expect(document.activeLayout.viewports.single.isOn, isFalse);
      },
    );

    test('vpon refuses the model tab', () async {
      final result = await run('layout.vpon', {'on': false});
      expect(result.status, CommandStatus.failed);
    });

    test('vplayer freezes a layer in the only viewport', () async {
      await run('layer.new', {'name': 'DIMS'});
      await run('layout.new');
      await run('layout.mview', {
        'corner1': [10, 10],
        'corner2': [200, 150],
        'scale': 1,
      });

      final frozen = await run('layout.vplayer', {'layers': 'DIMS'});
      expect(frozen.status, CommandStatus.ok, reason: frozen.message);
      expect(document.activeLayout.viewports.single.frozenLayers, ['DIMS']);

      final thawed = await run('layout.vplayer', {
        'layers': 'DIMS',
        'freeze': false,
      });
      expect(thawed.status, CommandStatus.ok, reason: thawed.message);
      expect(document.activeLayout.viewports.single.frozenLayers, isEmpty);

      await run('edit.undo');
      expect(document.activeLayout.viewports.single.frozenLayers, ['DIMS']);
    });

    test('vplayer refuses the model tab', () async {
      await run('layer.new', {'name': 'DIMS'});
      final result = await run('layout.vplayer', {'layers': 'DIMS'});
      expect(result.status, CommandStatus.failed);
    });

    test('vpmax opens model space through the viewport', () async {
      await run('layout.new');
      await run('layout.mview', {
        'corner1': [10, 10],
        'corner2': [200, 150],
        'scale': 0.5,
      });

      final result = await run('layout.vpmax');

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(document.activeLayout.isModelSpace, isTrue);
      expect(workspace.active!.maximizedLayoutName, 'Layout1');
      expect(workspace.active!.maximizedViewportIndex, 0);

      final back = await run('layout.vpmin');
      expect(back.status, CommandStatus.ok, reason: back.message);
      expect(document.activeLayoutName, 'Layout1');
      expect(workspace.active!.maximizedLayoutName, isNull);
    });

    test('vpmax refuses the model tab', () async {
      final result = await run('layout.vpmax');
      expect(result.status, CommandStatus.failed);
    });

    test('vpmin refuses when nothing is maximized', () async {
      final result = await run('layout.vpmin');
      expect(result.status, CommandStatus.failed);
    });

    test('mview honours an explicit scale', () async {
      document.addLayout(
        const Layout(name: 'Layout1', blockName: '*Paper_Space', tabOrder: 1),
      );
      await run('layout.update', {'name': 'Layout1', 'makeActive': true});

      final result = await run('layout.mview', {
        'corner1': [0, 0],
        'corner2': [100, 80],
        'scale': 0.1,
      });

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(document.activeLayout.viewports.single.scale, closeTo(0.1, 1e-12));
    });
  });

  group('plot', () {
    test('plots a named paper layout without switching tabs', () async {
      await run('layout.new', {'name': 'A3', 'width': 420, 'height': 297});
      await run('layout.update', {'name': 'Model', 'makeActive': true});
      final dir = tempDir(prefix: 'fancad_plot');
      final path = '${dir.path}/sheet.svg';

      final result = await run('print.export', {'path': path, 'layout': 'A3'});

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(document.activeLayoutName, 'Model');
      expect(result.data!['layout'], 'A3');
      final svg = File(path).readAsStringSync();
      expect(svg, contains('width="420'));
      expect(svg, contains('height="297'));
    });

    test('plot honours a window on the named layout', () async {
      await run('layout.new', {'name': 'A3', 'width': 420, 'height': 297});
      final dir = tempDir(prefix: 'fancad_plot');
      final path = '${dir.path}/window.svg';

      final result = await run('print.export', {
        'path': path,
        'layout': 'A3',
        'corner1': [10, 20],
        'corner2': [110, 80],
      });

      expect(result.status, CommandStatus.ok, reason: result.message);
      final svg = File(path).readAsStringSync();
      expect(svg, contains('width="100'));
      expect(svg, contains('height="60'));
    });

    test('plot refuses an unknown layout', () async {
      final result = await run('print.export', {
        'path': '/tmp/out.svg',
        'layout': 'Missing',
      });
      expect(result.status, CommandStatus.failed);
    });
  });

  group('xrefs', () {
    test('attach places an insert in model space', () async {
      final dir = tempDir(prefix: 'fancad_xref');
      final path = '${dir.path}/bracket.dxf';
      final foreign = CadDocument()
        ..addEntity(
          const LineEntity(id: 1, start: Vec2.zero(), end: Vec2(10, 0)),
        );
      await writeDxf(path, foreign);

      final result = await run('xref.attach', {
        'path': path,
        'at': [5, 6],
      });

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(document.blocks['BRACKET']!.isXref, isTrue);
      final insert = document.activeEntities.whereType<InsertEntity>().single;
      expect(insert.blockName, 'BRACKET');
      expect(insert.position, const Vec2(5, 6));
    });

    test('reload rereads the file and keeps the insert', () async {
      final dir = tempDir(prefix: 'fancad_xref');
      final path = '${dir.path}/part.dxf';
      await writeDxf(
        path,
        CadDocument()..addEntity(
          const LineEntity(id: 1, start: Vec2.zero(), end: Vec2(10, 0)),
        ),
      );

      await run('xref.attach', {
        'path': path,
        'at': [3, 4],
      });
      final insertId = document.activeEntities
          .whereType<InsertEntity>()
          .single
          .id;

      await writeDxf(
        path,
        CadDocument()..addEntity(
          const LineEntity(id: 1, start: Vec2.zero(), end: Vec2(20, 0)),
        ),
      );

      final result = await run('xref.reload');

      expect(result.status, CommandStatus.ok, reason: result.message);
      final insert = document.entity(insertId)! as InsertEntity;
      expect(insert.position, const Vec2(3, 4));
      final line =
          document.entity(document.blocks['PART']!.entityIds.single)!
              as LineEntity;
      expect(line.end.x, closeTo(20, 1e-9));
    });

    test('reload refuses when there is no xref', () async {
      final result = await run('xref.reload');
      expect(result.status, CommandStatus.failed);
    });

    test('reload refuses a missing file', () async {
      final dir = tempDir(prefix: 'fancad_xref');
      final path = '${dir.path}/gone.dxf';
      await writeDxf(
        path,
        CadDocument()..addEntity(
          const LineEntity(id: 1, start: Vec2.zero(), end: Vec2(10, 0)),
        ),
      );
      await run('xref.attach', {'path': path});
      File(path).deleteSync();

      final result = await run('xref.reload');

      expect(result.status, CommandStatus.failed);
      expect(document.blocks['GONE']!.entityIds, hasLength(1));
    });

    test('detach removes the insert and the xref block', () async {
      approveAll();
      final dir = tempDir(prefix: 'fancad_xref');
      final path = '${dir.path}/part.dxf';
      await writeDxf(
        path,
        CadDocument()..addEntity(
          const LineEntity(id: 1, start: Vec2.zero(), end: Vec2(10, 0)),
        ),
      );
      await run('xref.attach', {
        'path': path,
        'at': [3, 4],
      });

      final result = await run('xref.detach');

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(document.blocks.containsKey('PART'), isFalse);
      expect(document.activeEntities.whereType<InsertEntity>(), isEmpty);

      await run('edit.undo');
      expect(document.blocks['PART']!.isXref, isTrue);
      expect(
        document.activeEntities.whereType<InsertEntity>().single.position,
        const Vec2(3, 4),
      );
    });

    test('detach refuses when there is no xref', () async {
      final result = await run('xref.detach');
      expect(result.status, CommandStatus.failed);
    });

    test('bind keeps the insert and drops the file path', () async {
      final dir = tempDir(prefix: 'fancad_xref');
      final path = '${dir.path}/part.dxf';
      await writeDxf(
        path,
        CadDocument()..addEntity(
          const LineEntity(id: 1, start: Vec2.zero(), end: Vec2(10, 0)),
        ),
      );
      await run('xref.attach', {
        'path': path,
        'at': [3, 4],
      });

      final result = await run('xref.bind');

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(document.blocks['PART']!.isXref, isFalse);
      expect(
        document.activeEntities.whereType<InsertEntity>().single.position,
        const Vec2(3, 4),
      );

      final reload = await run('xref.reload');
      expect(reload.status, CommandStatus.failed);
    });

    test('bind refuses when there is no xref', () async {
      final result = await run('xref.bind');
      expect(result.status, CommandStatus.failed);
    });
  });

  group('print', () {
    test('export names the file instead of a byte count', () async {
      final dir = tempDir(prefix: 'fancad-print-');
      final path = '${dir.path}/sheet.svg';
      final result = await run('print.export', {'path': path});
      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(result.message, 'Exported sheet.svg');
      expect(plotSuggestedName('小乌龟2.dwg', 'pdf'), '小乌龟2.pdf');
      expect(plotSuggestedName('Drawing1', 'svg'), 'Drawing1.svg');
    });

    test('export without a path fails when nobody can pick a file', () async {
      final result = await run('print.export');
      expect(result.status, CommandStatus.failed);
    });

    test('a screenshot uses the canvas colour, a file stays white', () async {
      await drawLine(0, 50, 100, 50);
      const window = {
        'corner1': [0, 0],
        'corner2': [100, 100],
      };

      final dark = await run('print.export', {'format': 'png', ...window});
      expect(dark.status, CommandStatus.ok, reason: dark.message);
      final darkImage = await _pngPixels(_imageBytes(dark));
      expect(_argbAt(darkImage, 0, 0), ThemePreference.darkCanvas);
      expect(
        _centerColumnHasInk(darkImage, ThemePreference.darkCanvas, light: true),
        isTrue,
      );

      app.settings.set(SettingsKeys.themeBrightness, ThemePreference.light.id);
      final light = await run('print.export', {'format': 'png', ...window});
      expect(light.status, CommandStatus.ok, reason: light.message);
      final lightImage = await _pngPixels(_imageBytes(light));
      expect(_argbAt(lightImage, 0, 0), ThemePreference.lightCanvas);
      expect(
        _centerColumnHasInk(
          lightImage,
          ThemePreference.lightCanvas,
          light: false,
        ),
        isTrue,
      );

      final dir = tempDir(prefix: 'fancad-print-');
      final path = '${dir.path}/sheet.png';
      final file = await run('print.export', {'path': path, ...window});
      expect(file.status, CommandStatus.ok, reason: file.message);
      final paper = await _pngPixels(File(path).readAsBytesSync());
      expect(_argbAt(paper, 0, 0), 0xFFFFFFFF);
    });

    test(
      'a headless png export returns bytes and does not write a file',
      () async {
        await drawLine(0, 0, 12, 0);
        final result = await run('print.export', {'format': 'png'});
        expect(result.status, CommandStatus.ok, reason: result.message);
        final image = result.data!['image'] as Map<Object?, Object?>;
        expect(image['mime'], 'image/png');
        expect(result.data!.containsKey('path'), isFalse);
        final bytes = base64Decode('${image['data']}');
        expect(bytes.take(4), [0x89, 0x50, 0x4E, 0x47]);
        final jpg = await run('print.export', {'format': 'jpg'});
        expect(jpg.status, CommandStatus.failed);
      },
    );

    test('export can keep one layer and the selection window', () async {
      document
        ..putLayer(const LayerDef(name: 'A'))
        ..putLayer(const LayerDef(name: 'B'));
      final kept = await drawLine(0, 0, 8, 0);
      await run('edit.changeLayer', {
        'ids': [kept],
        'layer': 'A',
      });
      final dropped = await drawLine(0, 40, 8, 40);
      await run('edit.changeLayer', {
        'ids': [dropped],
        'layer': 'B',
      });
      workspace.active!.session.selection
        ..clear()
        ..add(kept);

      final dir = tempDir(prefix: 'fancad-print-');
      final path = '${dir.path}/layers.svg';
      final result = await run('print.export', {
        'path': path,
        'layers': 'A',
        'scope': 'selection',
      });
      expect(result.status, CommandStatus.ok, reason: result.message);
      final svg = File(path).readAsStringSync();
      expect('<path'.allMatches(svg).length, 1);
      expect(svg, contains('d="M 0.0 -0.0 L 8.0 -0.0"'));
      expect(svg, isNot(contains('-40')));
    });

    test('png and jpg write the same window', () async {
      await drawLine(0, 0, 20, 0);
      final dir = tempDir(prefix: 'fancad-print-');
      final pngPath = '${dir.path}/sheet.png';
      final jpgPath = '${dir.path}/sheet.jpg';
      final png = await run('print.export', {'path': pngPath});
      final jpg = await run('print.export', {'path': jpgPath});
      expect(png.status, CommandStatus.ok, reason: png.message);
      expect(jpg.status, CommandStatus.ok, reason: jpg.message);
      final pngBytes = File(pngPath).readAsBytesSync();
      final jpgBytes = File(jpgPath).readAsBytesSync();
      expect(pngBytes.take(4), [0x89, 0x50, 0x4E, 0x47]);
      expect(jpgBytes.take(2), [0xFF, 0xD8]);
    });

    test('exportPdf writes a vector PDF of the current layout', () async {
      final dir = tempDir(prefix: 'fancad-print-');
      final path = '${dir.path}/sheet.pdf';
      final result = await run('print.export', {'path': path});
      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(result.data!['layout'], 'Model');
      expect(result.data!['path'], path);
      expect(File(path).readAsBytesSync(), isNotEmpty);
      expect(
        String.fromCharCodes(File(path).readAsBytesSync().take(5)),
        '%PDF-',
      );
    });

    test('a .pdf path writes PDF when format is omitted', () async {
      final dir = tempDir(prefix: 'fancad-print-');
      final path = '${dir.path}/alias.pdf';
      final result = await run('print.export', {'path': path});
      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(
        String.fromCharCodes(File(path).readAsBytesSync().take(5)),
        '%PDF-',
      );
    });

    test('a plot window needs both corners and a positive size', () async {
      final dir = tempDir(prefix: 'fancad-print-');
      expect(
        (await run('print.export', {
          'path': '${dir.path}/half.pdf',
          'corner1': [0, 0],
        })).status,
        CommandStatus.failed,
      );
      expect(
        (await run('print.export', {
          'path': '${dir.path}/flat.svg',
          'corner1': [0, 0],
          'corner2': [10, 0],
        })).status,
        CommandStatus.failed,
      );
      expect(
        (await run('print.export', {
          'path': '${dir.path}/missing.pdf',
          'layout': 'Ghost',
        })).status,
        CommandStatus.failed,
      );
    });
  });

  group('layout list', () {
    test(
      'list reports Model as the only current tab on a blank drawing',
      () async {
        final result = await run('layout.list');
        expect(result.status, CommandStatus.ok);
        expect(result.message, '1 layout(s).');

        final layouts = (result.data!['layouts']! as List)
            .cast<Map<String, Object?>>();
        expect(layouts, hasLength(1));
        expect(layouts.single['name'], 'Model');
        expect(layouts.single['model'], isTrue);
        expect(layouts.single['current'], isTrue);
        expect(layouts.single['viewports'], 0);
        expect(layouts.single['tabOrder'], 0);
        expect(layouts.single.containsKey('plotWindow'), isFalse);
      },
    );

    test(
      'list marks the paper tab current and includes plot window and viewports',
      () async {
        expect((await run('layout.new')).status, CommandStatus.ok);
        expect(
          (await run('layout.update', {
            'width': 420,
            'height': 297,
            'rotation': 90,
            'corner1': [10, 20],
            'corner2': [110, 80],
            'scale': 2,
            'fit': false,
            'offset': [5, 7],
          })).status,
          CommandStatus.ok,
        );
        expect(
          (await run('layout.mview', {
            'corner1': [10, 10],
            'corner2': [200, 150],
            'scale': 1,
          })).status,
          CommandStatus.ok,
        );

        final result = await run('layout.list');
        expect(result.status, CommandStatus.ok);
        expect(result.message, '2 layout(s).');

        final layouts = (result.data!['layouts']! as List)
            .cast<Map<String, Object?>>();
        final model = layouts.firstWhere((layout) => layout['name'] == 'Model');
        final paper = layouts.firstWhere(
          (layout) => layout['name'] == 'Layout1',
        );

        expect(model['current'], isFalse);
        expect(model['model'], isTrue);

        expect(paper['current'], isTrue);
        expect(paper['model'], isFalse);
        expect(paper['paper'], [420.0, 297.0]);
        expect(paper['viewports'], 1);
        expect(paper['tabOrder'], 1);
        expect(paper['plotRotation'], 90);
        expect(paper['plotScale'], 2);
        expect(paper['plotFit'], isFalse);
        expect(paper['plotOffset'], [5.0, 7.0]);
        expect(paper['plotWindow'], [10.0, 20.0, 110.0, 80.0]);
      },
    );
  });

  group('audit', () {
    test('audit of a blank drawing is a clean DXF round trip', () async {
      final result = await run('file.audit');
      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(result.data!['clean'], isTrue);
      expect(result.data!['sourceEntities'], 0);
      expect(result.message, contains('0 entities'));
    });

    test(
      'audit keeps a line and a paper tab after the temp DXF round trip',
      () async {
        expect(
          (await run('draw.line', {
            'start': [0, 0],
            'end': [10, 0],
          })).status,
          CommandStatus.ok,
        );
        expect(
          (await run('layout.new', {'name': 'A3'})).status,
          CommandStatus.ok,
        );

        final result = await run('file.audit');
        expect(result.status, CommandStatus.ok, reason: result.message);
        expect(result.data!['clean'], isTrue);
        expect(result.data!['sourceEntities'], 1);
        expect(result.data!['missingLayouts'], isEmpty);
        expect(result.message, contains('1 entities'));
      },
    );
  });
}

Uint8List _imageBytes(CommandResult result) {
  final image = result.data!['image'] as Map<Object?, Object?>;
  return base64Decode('${image['data']}');
}

Future<({int width, int height, ByteData pixels})> _pngPixels(
  Uint8List png,
) async {
  final codec = await ui.instantiateImageCodec(png);
  final frame = await codec.getNextFrame();
  final image = frame.image;
  final pixels = await image.toByteData();
  image.dispose();
  codec.dispose();
  return (width: image.width, height: image.height, pixels: pixels!);
}

int _argbAt(({int width, int height, ByteData pixels}) image, int x, int y) {
  final index = (y * image.width + x) * 4;
  final r = image.pixels.getUint8(index);
  final g = image.pixels.getUint8(index + 1);
  final b = image.pixels.getUint8(index + 2);
  final a = image.pixels.getUint8(index + 3);
  return (a << 24) | (r << 16) | (g << 8) | b;
}

/// The centre column of a horizontal stroke. [light] expects ACI 7 on a dark
/// canvas; otherwise the same index is black on a light canvas.
bool _centerColumnHasInk(
  ({int width, int height, ByteData pixels}) image,
  int background, {
  required bool light,
}) {
  final x = image.width ~/ 2;
  for (var y = 0; y < image.height; y++) {
    final pixel = _argbAt(image, x, y);
    if (pixel == background) continue;
    final r = (pixel >> 16) & 0xFF;
    final g = (pixel >> 8) & 0xFF;
    final b = pixel & 0xFF;
    if (light) {
      if (r > 100 && g > 100 && b > 100) return true;
    } else if (r < 180 && g < 180 && b < 180) {
      return true;
    }
  }
  return false;
}
