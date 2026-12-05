import 'dart:ui';

import 'package:fancad/fancad.dart';
import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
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

void main() {
  setUp(() {
    app = Headless();
  });

  group('units', () {
    test('UNITS writes \$INSUNITS as a first-class drawing unit', () async {
      expect(document.insUnits, InsUnits.unitless);
      final result = await run('view.units', {'units': 'mm'});
      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(document.insUnits, InsUnits.millimeters);
      expect(document.headerVariables[r'$INSUNITS'], '4');
    });
  });

  group('layers', () {
    test('new layer becomes current and is undoable', () async {
      final result = await run('layer.new', {'name': 'DIMS', 'color': '1'});

      expect(result.status, CommandStatus.ok);
      expect(document.currentLayer, 'DIMS');

      await run('edit.undo');
      expect(document.layer('DIMS'), isNull);
      expect(document.currentLayer, '0');
    });

    test('update renames a layer and moves every object on it', () async {
      await run('layer.new', {'name': 'WALL'});
      final id = await drawLine(0, 0, 10, 0);

      final result = await run('layer.update', {
        'name': 'WALL',
        'newName': 'PARTITION',
        'color': '3',
        'locked': true,
      });

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(document.layer('WALL'), isNull);
      expect(document.layer('PARTITION')!.color, const CadColor.indexed(3));
      expect(document.layer('PARTITION')!.locked, isTrue);
      expect(document.currentLayer, 'PARTITION');
      expect(document.entity(id)!.props.layer, 'PARTITION');

      await run('edit.undo');
      expect(document.layer('WALL'), isNotNull);
      expect(document.layer('PARTITION'), isNull);
      expect(document.currentLayer, 'WALL');
      expect(document.entity(id)!.props.layer, 'WALL');
    });

    test(
      'update renames references in block definitions and paper space',
      () async {
        await run('layer.new', {'name': 'WALL'});
        final props = EntityProps.defaults.copyWith(layer: 'WALL');
        final blockEntity = document.addEntity(
          LineEntity(
            id: 0,
            props: props,
            start: Vec2.zero(),
            end: const Vec2(1, 0),
          ),
          blockName: 'DETAIL',
        );
        await run('layout.new', {'name': 'Sheet'});
        final paperEntity = document.addEntity(
          LineEntity(
            id: 0,
            props: props,
            start: Vec2.zero(),
            end: const Vec2(2, 0),
          ),
          blockName: document.activeLayout.blockName,
        );

        final result = await run('layer.update', {
          'name': 'WALL',
          'newName': 'PARTITION',
        });

        expect(result.status, CommandStatus.ok, reason: result.message);
        expect(document.entity(blockEntity.id)!.props.layer, 'PARTITION');
        expect(document.entity(paperEntity.id)!.props.layer, 'PARTITION');

        await run('edit.undo');
        expect(document.entity(blockEntity.id)!.props.layer, 'WALL');
        expect(document.entity(paperEntity.id)!.props.layer, 'WALL');
      },
    );

    test('update with no changes leaves the undo stack alone', () async {
      await run('layer.new', {'name': 'KEEP'});
      final depth = workspace.active!.session.history.depth;

      final result = await run('layer.update', {'name': 'KEEP'});

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(workspace.active!.session.history.depth, depth);
    });

    test('toggling visibility flips the layer state', () async {
      await run('layer.new', {'name': 'GRID'});

      await run('layer.toggleVisible', {'name': 'GRID'});
      expect(document.layer('GRID')!.visible, isFalse);

      await run('layer.toggleVisible', {'name': 'GRID'});
      expect(document.layer('GRID')!.visible, isTrue);
    });

    test('isolate turns off every other layer', () async {
      await run('layer.new', {'name': 'A'});
      await run('layer.new', {'name': 'B'});

      await run('layer.isolate', {'name': 'A'});

      expect(document.layer('A')!.visible, isTrue);
      expect(document.layer('B')!.visible, isFalse);
      expect(document.layer('0')!.visible, isFalse);
    });

    test('isolate hides every object except the selection', () async {
      final keep = await drawLine(0, 0, 10, 0);
      final other = await drawLine(0, 5, 10, 5);

      final result = await run('view.isolateObjects', {
        'ids': [keep],
      });

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(document.entity(keep)!.props.visible, isTrue);
      expect(document.entity(other)!.props.visible, isFalse);

      await run('view.unisolateObjects');
      expect(document.entity(other)!.props.visible, isTrue);
    });

    test('hide turns off the selection and unisolate restores it', () async {
      final id = await drawLine(0, 0, 1, 0);

      await run('view.hideObjects', {
        'ids': [id],
      });
      expect(document.entity(id)!.props.visible, isFalse);

      await run('view.unisolateObjects');
      expect(document.entity(id)!.props.visible, isTrue);
    });

    test('layer 0 cannot be deleted', () async {
      final result = await run('layer.delete', {'name': '0'});
      expect(result.status, CommandStatus.failed);
    });

    test(
      'deleting a populated layer is declined without an approver',
      () async {
        await run('layer.new', {'name': 'JUNK'});
        await drawLine(0, 0, 1, 0);

        // Nothing is listening for approvals, so the destructive path must
        // refuse rather than proceed or hang.
        final result = await run('layer.delete', {'name': 'JUNK'});

        expect(result.status, CommandStatus.cancelled);
        expect(document.layer('JUNK'), isNotNull);
        expect(document.entityCount, 1);
      },
    );

    test('deleting a populated layer proceeds once approved', () async {
      await run('layer.new', {'name': 'JUNK'});
      await drawLine(0, 0, 1, 0);
      final subscription = workspace.approvals.listen(
        (request) => request.approve(),
      );
      addTearDown(subscription.cancel);

      final result = await run('layer.delete', {'name': 'JUNK'});

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(document.layer('JUNK'), isNull);
      expect(document.entityCount, 0);
      expect(document.currentLayer, '0');
    });

    test('deleting the current layer makes layer 0 current', () async {
      await run('layer.new', {'name': 'TEMP'});
      expect(document.currentLayer, 'TEMP');

      final result = await run('layer.delete', {'name': 'TEMP'});

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(document.layer('TEMP'), isNull);
      expect(document.currentLayer, '0');
    });
  });

  group('selection', () {
    test('select all picks up every entity', () async {
      await drawLine(0, 0, 10, 0);
      await drawLine(0, 5, 10, 5);

      await run('select.all');

      expect(workspace.active!.selection.length, 2);
    });

    test('select by layer filters correctly', () async {
      await drawLine(0, 0, 1, 0);
      await run('layer.new', {'name': 'OTHER'});
      await drawLine(0, 1, 1, 1);

      await run('select.byLayer', {'layer': 'OTHER'});

      expect(workspace.active!.selection.length, 1);
    });

    test('select by colour matches the stored colour only', () async {
      await drawLine(0, 0, 1, 0);
      final painted = await drawLine(0, 1, 1, 1);
      await run('edit.changeColor', {
        'ids': [painted],
        'color': '1',
      });

      final result = await run('select.byColor', {'color': '1'});

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(workspace.active!.selection.ids, [painted]);
    });

    test('select by linetype matches the stored linetype only', () async {
      await drawLine(0, 0, 1, 0);
      final dashed = await drawLine(0, 1, 1, 1);
      await run('edit.changeLinetype', {
        'ids': [dashed],
        'linetype': 'DASHED',
      });

      final result = await run('select.byLinetype', {'linetype': 'dashed'});

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(workspace.active!.selection.ids, [dashed]);
    });

    test('select by lineweight matches the stored weight only', () async {
      await drawLine(0, 0, 1, 0);
      final thick = await drawLine(0, 1, 1, 1);
      await run('edit.changeLineweight', {
        'ids': [thick],
        'weight': '0.25',
      });

      final result = await run('select.byLineweight', {'weight': '25'});

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(workspace.active!.selection.ids, [thick]);
    });

    test('select by type keeps only that kind of object', () async {
      await drawLine(0, 0, 1, 0);
      final circle = await run('draw.circle', {
        'center': [0, 0],
        'radius': 3,
      });
      final circleId = (circle.data!['ids']! as List).first as int;

      final result = await run('select.byType', {'kind': 'CIRCLE'});

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(workspace.active!.selection.ids, [circleId]);
    });

    test('select by type accepts a polyline alias', () async {
      await drawLine(0, 0, 1, 0);
      final created = await run('draw.polyline', {
        'points': [
          [0, 0],
          [2, 0],
          [2, 2],
        ],
      });
      final id = (created.data!['ids']! as List).first as int;

      final result = await run('select.byType', {'kind': 'lwpolyline'});

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(workspace.active!.selection.ids, [id]);
    });

    test('select by type refuses an unknown kind', () async {
      final result = await run('select.byType', {'kind': 'widget'});

      expect(result.status, CommandStatus.failed);
      expect(result.message, contains('not an object type'));
    });

    test('select by block keeps only inserts of that definition', () async {
      final a = await drawLine(0, 0, 2, 0);
      final created = await run('edit.block', {
        'ids': [a],
        'name': 'STUD',
        'base': [0, 0],
      });
      final first = (created.data!['ids']! as List).first as int;
      final extra = await run('edit.insert', {
        'name': 'STUD',
        'at': [10, 0],
      });
      final second = (extra.data!['ids']! as List).first as int;
      final other = await drawLine(0, 4, 2, 4);
      await run('edit.block', {
        'ids': [other],
        'name': 'PIN',
        'base': [0, 4],
      });

      final result = await run('select.byBlock', {'name': 'stud'});

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect(workspace.active!.selection.ids.toSet(), {first, second});
    });

    test('select by block refuses an unknown name', () async {
      final result = await run('select.byBlock', {'name': 'MISSING'});

      expect(result.status, CommandStatus.failed);
      expect(result.message, contains('no insertable block'));
    });

    test('deselect clears a leftover pick', () async {
      await run('draw.line', {
        'start': [0, 0],
        'end': [1, 0],
      });
      expect(workspace.active!.session.selection.ids, isNotEmpty);

      final result = await run('select.none');
      expect(result.status, CommandStatus.ok);
      expect(workspace.active!.session.selection.ids, isEmpty);
    });

    test('invert swaps the leftover pick for everything else', () async {
      final first = await run('draw.line', {
        'start': [0, 0],
        'end': [1, 0],
      });
      final second = await run('draw.circle', {
        'center': [0, 0],
        'radius': 2,
      });
      final a = (first.data!['ids']! as List).first as int;
      final b = (second.data!['ids']! as List).first as int;
      workspace.active!.session.selection.replace([a]);

      final result = await run('select.invert');
      expect(result.status, CommandStatus.ok);
      expect(workspace.active!.session.selection.ids.toSet(), {b});
    });

    test(
      'similar grows the selection by kind and layer, not by a missing pick',
      () async {
        expect((await run('select.similar')).status, CommandStatus.failed);

        await run('layer.new', {'name': 'WALLS'});
        await run('layer.setCurrent', {'name': '0'});
        final seed = await run('draw.line', {
          'start': [0, 0],
          'end': [1, 0],
        });
        await run('draw.line', {
          'start': [2, 0],
          'end': [3, 0],
        });
        await run('layer.setCurrent', {'name': 'WALLS'});
        await run('draw.line', {
          'start': [4, 0],
          'end': [5, 0],
        });
        await run('draw.circle', {
          'center': [0, 0],
          'radius': 1,
        });

        final id = (seed.data!['ids']! as List).first as int;
        workspace.active!.session.selection.replace([id]);
        final result = await run('select.similar');
        expect(result.status, CommandStatus.ok);
        expect(workspace.active!.session.selection.ids, hasLength(2));
        expect(
          workspace.active!.session.selection.ids.every((each) {
            final entity = document.entity(each);
            return entity is LineEntity && entity.props.layer == '0';
          }),
          isTrue,
        );
      },
    );
  });

  group('zoom', () {
    double scale() => workspace.active!.viewport.viewport.scale;

    test('zoom extents refuses an empty drawing', () async {
      workspace.active!.viewport.setSize(const Size(800, 600), 1);
      expect((await run('view.zoomExtents')).status, CommandStatus.failed);
    });

    test('zoom in, out and extents change the camera', () async {
      workspace.active!.viewport.setSize(const Size(800, 600), 1);
      await run('draw.line', {
        'start': [0, 0],
        'end': [100, 0],
      });
      await run('view.zoomExtents');
      final fitted = scale();

      await run('view.zoomIn');
      expect(scale(), closeTo(fitted * 2, 1e-9));

      await run('view.zoomOut');
      expect(scale(), closeTo(fitted, 1e-9));
    });

    test('zoom selected and zoom window frame the requested area', () async {
      workspace.active!.viewport.setSize(const Size(800, 600), 1);
      final created = await run('draw.line', {
        'start': [0, 0],
        'end': [40, 0],
      });
      final id = (created.data!['ids']! as List).first as int;
      workspace.active!.session.selection.clear();

      expect((await run('view.zoomSelected')).status, CommandStatus.failed);

      workspace.active!.session.selection.replace([id]);
      expect((await run('view.zoomSelected')).status, CommandStatus.ok);
      final selected = scale();

      await run('view.zoomWindow', {
        'corner1': [0, -1],
        'corner2': [4, 1],
      });
      expect(scale(), greaterThan(selected));
    });

    test('regen reports success without touching the drawing', () async {
      final result = await run('view.regen');
      expect(result.status, CommandStatus.ok);
      expect(result.message, contains('regenerated'));
      expect(document.entityCount, 0);
    });
  });

  test(
    'select.set replaces the selection and an empty list clears it',
    () async {
      final kept = await drawLine(0, 0, 1, 0);
      await drawLine(0, 1, 1, 1);
      final selected = await run('select.set', {
        'ids': [kept],
      });
      expect(selected.status, CommandStatus.ok, reason: selected.message);
      expect(workspace.active!.session.selection.ids, [kept]);

      final cleared = await run('select.set', {'ids': <int>[]});
      expect(cleared.status, CommandStatus.ok, reason: cleared.message);
      expect(workspace.active!.session.selection.ids, isEmpty);
    },
  );
}
