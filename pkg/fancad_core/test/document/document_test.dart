import 'package:fancad_core/src/core.dart';
import 'package:test/test.dart';

void main() {
  group('BlockRecord', () {
    test('xref and copyWith keep the entity list', () {
      const block = BlockRecord(
        name: 'TITLE',
        entityIds: [1, 2],
        xrefPath: 'a.dwg',
      );
      expect(block.isXref, isTrue);
      expect(block.copyWith(xrefPath: '').isXref, isFalse);
      expect(block.toString(), contains('2 entities'));
    });
  });

  group('Layout', () {
    test('plot rotation snaps to quarters and copy can clear the window', () {
      expect(Layout.normalizePlotRotation(80), 90);
      expect(Layout.normalizePlotRotation(-90), 270);
      expect(Layout.normalizePlotRotation(20), 0);
      expect(Layout.normalizePlotRotation(400), 0);
      expect(Layout.normalizePlotRotation(-45), 270);
      const sheet = Layout(
        name: 'A3',
        blockName: '*Paper_Space',
        plotWindow: Bounds2(0, 0, 10, 10),
        viewports: [
          PaperViewport(
            paperBounds: Bounds2(20, 20, 100, 80),
            modelCenter: Vec2.zero(),
          ),
        ],
      );
      expect(sheet.hasCustomPlotPlacement, isFalse);
      expect(sheet.copyWith(plotOffsetX: 0.5).hasCustomPlotPlacement, isTrue);
      expect(sheet.viewportIndexAt(50, 50), 0);
      expect(sheet.viewportIndexAt(0, 0), isNull);
      expect(sheet.copyWith(plotWindow: null).plotWindow, isNull);
      expect(sheet.copyWith(plotFit: true).hasCustomPlotPlacement, isTrue);
      expect(sheet.toString(), contains('A3'));
    });
  });

  group('DocumentChange', () {
    test('merge unions ids and regeneration flags', () {
      const empty = DocumentChange();
      expect(empty.isEmpty, isTrue);
      final merged = const DocumentChange(
        added: [1],
      ).merge(const DocumentChange(removed: [2], tablesChanged: true));
      expect(merged.added, [1]);
      expect(merged.removed, [2]);
      expect(merged.requiresFullRegeneration, isTrue);
      expect(merged.isNotEmpty, isTrue);
    });
  });

  group('CadDocument', () {
    test('add, replace and remove keep owner and draw order', () {
      final document = CadDocument();
      expect(document.isEmpty, isTrue);
      final first = document.addEntity(
        const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(10, 0)),
      );
      final second = document.addEntity(
        const PointEntity(id: 0, position: Vec2(1, 1)),
      );
      expect(first.id, isNot(0));
      expect(document.ownerOf(first.id), document.modelSpaceBlockName);
      expect(document.entityIndexOf(second.id), 1);
      expect(document.activeEntities.map((e) => e.id), [first.id, second.id]);

      document.replaceEntity(
        LineEntity(
          id: first.id,
          start: const Vec2(1, 0),
          end: const Vec2(11, 0),
        ),
      );
      expect((document.entity(first.id)! as LineEntity).start.x, 1);

      expect(document.removeEntity(second.id)?.kind, EntityKind.point);
      expect(document.entity(second.id), isNull);
      expect(document.entityIndexOf(second.id), isNull);
      expect(document.entityCount, 1);
    });

    test('insertEntity restores an id at a specific draw-order index', () {
      final document = CadDocument();
      final a = document.addEntity(
        const PointEntity(id: 0, position: Vec2.zero()),
      );
      final c = document.addEntity(
        const PointEntity(id: 0, position: Vec2(2, 0)),
      );
      document.insertEntity(
        const PointEntity(id: 50, position: Vec2(1, 0)),
        blockName: document.modelSpaceBlockName,
        index: 1,
      );
      expect(
        document.entitiesOf(document.modelSpaceBlockName).map((e) => e.id),
        [a.id, 50, c.id],
      );
    });

    test('layer 0 and Standard dimstyle cannot be removed', () {
      final document = CadDocument()
        ..putLayer(const LayerDef(name: 'WALLS'))
        ..putLineType(LineTypeDef.dashed)
        ..putTextStyle(const TextStyleDef(name: 'Notes'))
        ..putDimStyle(const DimStyleDef(name: 'ARCH'))
        ..currentDimStyle = 'ARCH'
        ..currentTextStyle = 'Notes';
      expect(document.removeLayer('0'), isNull);
      expect(document.removeLayer('NOPE'), isNull);
      expect(document.layer('0'), isNotNull);
      expect(document.removeLayer('WALLS')?.name, 'WALLS');
      expect(document.removeDimStyle('Standard'), isNull);
      expect(document.removeDimStyle('nope'), isNull);
      expect(document.removeDimStyle('arch')?.name, 'ARCH');
      expect(document.currentDimStyle, 'Standard');
      expect(document.removeTextStyle('Standard'), isNull);
      expect(document.removeTextStyle('nope'), isNull);
      expect(document.removeTextStyle('notes')?.name, 'Notes');
      expect(document.currentTextStyle, 'Standard');
      expect(document.namedTextStyle('nope'), isNull);
      expect(document.dimStyle('missing').name, 'Standard');
      expect(document.namedDimStyle('nope'), isNull);
    });

    test('blocks rename unless they are layout containers', () {
      final document = CadDocument();
      final line = document.addEntity(
        const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(4, 0)),
        blockName: 'DOOR',
      );
      expect(document.renameBlock('DOOR', 'LEAF'), isTrue);
      expect(document.ownerOf(line.id), 'LEAF');
      expect(document.renameBlock('*Model_Space', 'Nope'), isFalse);
      expect(document.removeBlock('LEAF')?.entityIds, [line.id]);
      expect(document.entity(line.id), isNull);
      expect(
        document.insertableBlocks.map((b) => b.name),
        isNot(contains('*Model_Space')),
      );
    });

    test('paper layouts can be added, activated and removed', () {
      final document = CadDocument();
      expect(document.setActiveLayout('missing'), isFalse);
      expect(document.activeLayoutName, 'Model');
      document.addLayout(
        const Layout(name: 'A3', blockName: '*Paper_Space', tabOrder: 1),
      );
      expect(document.setActiveLayout('A3'), isTrue);
      expect(document.activeLayoutName, 'A3');
      expect(document.removeLayout('Model'), isFalse);
      expect(document.removeLayout('A3'), isTrue);
      expect(document.activeLayoutName, 'Model');
    });

    test(
      'block bounds ignore frozen members and refresh when a layer changes',
      () {
        final document = CadDocument()
          ..putLayer(const LayerDef(name: 'FAR'))
          ..putBlock(const BlockRecord(name: 'MARK', entityIds: []));
        document.addEntity(
          const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(4, 0)),
          blockName: 'MARK',
        );
        document.addEntity(
          const LineEntity(
            id: 0,
            props: EntityProps(layer: 'FAR'),
            start: Vec2.zero(),
            end: Vec2(400, 0),
          ),
          blockName: 'MARK',
        );
        expect(document.boundsOf('MARK').maxX, closeTo(400, 1e-9));

        document.putLayer(const LayerDef(name: 'FAR', frozen: true));
        expect(document.boundsOf('MARK').maxX, closeTo(4, 1e-9));
      },
    );

    test('queryVisible refreshes insert bounds after a layer freeze', () {
      final document = CadDocument()
        ..putLayer(const LayerDef(name: 'FAR'))
        ..putBlock(const BlockRecord(name: 'MARK', entityIds: []));
      document.addEntity(
        const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(4, 0)),
        blockName: 'MARK',
      );
      document.addEntity(
        const LineEntity(
          id: 0,
          props: EntityProps(layer: 'FAR'),
          start: Vec2(200, 0),
          end: Vec2(400, 0),
        ),
        blockName: 'MARK',
      );
      final insert = document.addEntity(
        const InsertEntity(id: 0, blockName: 'MARK', position: Vec2.zero()),
      );
      const far = Bounds2(190, -1, 410, 1);
      const near = Bounds2(-1, -1, 5, 1);
      expect(document.queryVisible(far), [insert.id]);

      document.putLayer(const LayerDef(name: 'FAR', frozen: true));
      expect(document.queryVisible(far), isEmpty);
      expect(document.queryVisible(near), [insert.id]);

      document.putLayer(const LayerDef(name: 'FAR'));
      expect(document.queryVisible(far), [insert.id]);
    });

    test(
      'queryVisible still finds earlier entities after a new layer is added',
      () {
        final document = CadDocument();
        final first = document.addEntity(
          const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(4, 0)),
        );
        expect(document.queryVisible(const Bounds2(-1, -1, 5, 1)), [first.id]);

        document.putLayer(const LayerDef(name: 'ROOF'));
        final second = document.addEntity(
          const LineEntity(
            id: 0,
            props: EntityProps(layer: 'ROOF'),
            start: Vec2(10, 0),
            end: Vec2(14, 0),
          ),
        );
        expect(
          document.queryVisible(const Bounds2(-1, -1, 15, 1)),
          unorderedEquals([first.id, second.id]),
        );
      },
    );

    test('extents ignore frozen layers and hidden entities', () {
      final document = CadDocument()
        ..putLayer(const LayerDef(name: 'FAR', frozen: true))
        ..addEntity(
          const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(10, 0)),
        )
        ..addEntity(
          const LineEntity(
            id: 0,
            props: EntityProps(layer: 'FAR'),
            start: Vec2.zero(),
            end: Vec2(1000, 0),
          ),
        )
        ..addEntity(
          const LineEntity(
            id: 0,
            props: EntityProps(visible: false),
            start: Vec2.zero(),
            end: Vec2(0, 500),
          ),
        );
      expect(document.extents.maxX, closeTo(10, 1e-9));
      expect(document.extents.maxY, closeTo(0, 1e-9));
    });

    test('a ray is findable far away without stretching extents', () {
      final document = CadDocument();
      final ray = document.addEntity(
        const RayEntity(id: 0, origin: Vec2.zero(), direction: Vec2(1, 0)),
      );
      expect(document.extents, const Bounds2(0, 0, 0, 0));
      expect(document.queryVisible(const Bounds2(1000, -1, 1001, 1)), [ray.id]);
    });

    test('hidden geometry cannot invent model extents', () {
      final document = CadDocument()
        ..addEntity(
          const LineEntity(
            id: 1,
            props: EntityProps(visible: false),
            start: Vec2.zero(),
            end: Vec2(10, 0),
          ),
        );
      expect(document.extents.isEmpty, isTrue);
    });

    test('a NaN or infinite point cannot collapse Zoom Extents', () {
      final document = CadDocument()
        ..addEntity(
          const LineEntity(id: 1, start: Vec2.zero(), end: Vec2(10, 4)),
        )
        ..addEntity(
          const LineEntity(
            id: 2,
            start: Vec2(-1e41, 0),
            end: Vec2(-1e41, double.nan),
          ),
        )
        ..addEntity(
          const PointEntity(id: 3, position: Vec2(double.infinity, 3)),
        );
      expect(document.extents.minX, closeTo(0, 1e-9));
      expect(document.extents.minY, closeTo(0, 1e-9));
      expect(document.extents.maxX, closeTo(10, 1e-9));
      expect(document.extents.maxY, closeTo(4, 1e-9));
      expect(document.queryVisible(const Bounds2(-1, -1, 11, 5)), [1]);
    });

    test('an unused block with world-coord junk cannot stretch extents', () {
      final document = CadDocument()
        ..putBlock(const BlockRecord(name: 'bk'))
        ..addEntity(
          const LineEntity(
            id: 1,
            start: Vec2(296000, 160000),
            end: Vec2(296100, 160000),
          ),
          blockName: 'bk',
        )
        ..addEntity(
          const LineEntity(id: 2, start: Vec2.zero(), end: Vec2(10, 4)),
        );
      expect(document.extents.minX, closeTo(0, 1e-9));
      expect(document.extents.maxX, closeTo(10, 1e-9));
    });

    test(
      'a world-coord insert cannot stretch Zoom Extents among local lines',
      () {
        final document = CadDocument()..putBlock(const BlockRecord(name: 'bk'));
        for (var i = 0; i < 20; i++) {
          document.addEntity(
            LineEntity(id: i, start: Vec2(i * 10, 0), end: Vec2(i * 10 + 5, 1)),
          );
        }
        document
          ..addEntity(
            const LineEntity(
              id: 100,
              start: Vec2(296000, 160000),
              end: Vec2(296100, 160000),
            ),
            blockName: 'bk',
          )
          ..addEntity(
            const InsertEntity(
              id: 101,
              blockName: 'bk',
              position: Vec2(50, 0),
              scale: Vec2(20, 20),
            ),
          );
        expect(document.extents.minX, closeTo(0, 20));
        expect(document.extents.maxX, lessThan(1000));
      },
    );

    test('an insert of a local tick stays near the insertion point', () {
      final document = CadDocument()
        ..putBlock(const BlockRecord(name: '_Oblique'))
        ..addEntity(
          const LineEntity(id: 1, start: Vec2.zero(), end: Vec2(1, 0.5)),
          blockName: '_Oblique',
        );
      for (var i = 0; i < 8; i++) {
        document.addEntity(
          InsertEntity(
            id: 10 + i,
            blockName: '_Oblique',
            position: Vec2(100.0 * i, 20),
            scale: const Vec2(15, 15),
          ),
        );
      }
      expect(document.extents.minX, closeTo(0, 1e-9));
      expect(document.extents.maxX, closeTo(715, 1e-9));
      expect(document.extents.height, lessThan(20));
    });

    test(
      'an insert frames local geometry after subtracting the block base',
      () {
        final document = CadDocument()
          ..putBlock(const BlockRecord(name: 'TICK', basePoint: Vec2(100, 50)))
          ..addEntity(
            const LineEntity(id: 1, start: Vec2(100, 50), end: Vec2(101, 50)),
            blockName: 'TICK',
          )
          ..addEntity(
            const InsertEntity(
              id: 2,
              blockName: 'TICK',
              position: Vec2(10, 20),
            ),
          );
        expect(document.extents.minX, closeTo(10, 1e-9));
        expect(document.extents.minY, closeTo(20, 1e-9));
        expect(document.extents.maxX, closeTo(11, 1e-9));
        expect(document.extents.maxY, closeTo(20, 1e-9));
      },
    );

    test('DrawingData.extents subtracts the block base point too', () {
      final document = DrawingData()
        ..putBlock(const BlockRecord(name: 'TICK', basePoint: Vec2(100, 50)))
        ..addEntity(
          const LineEntity(id: 1, start: Vec2(100, 50), end: Vec2(101, 50)),
          blockName: 'TICK',
        )
        ..addEntity(
          const InsertEntity(id: 2, blockName: 'TICK', position: Vec2(10, 20)),
        );
      expect(document.extents.minX, closeTo(10, 1e-9));
      expect(document.extents.minY, closeTo(20, 1e-9));
      expect(document.extents.maxX, closeTo(11, 1e-9));
      expect(document.extents.maxY, closeTo(20, 1e-9));
    });

    test('queryVisible skips hidden entities and respects the index', () {
      final document = CadDocument();
      final visible = document.addEntity(
        const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(5, 0)),
      );
      document.addEntity(
        const LineEntity(
          id: 0,
          props: EntityProps(visible: false),
          start: Vec2(0, 1),
          end: Vec2(5, 1),
        ),
      );
      expect(document.queryVisible(const Bounds2(-1, -1, 6, 6)), [visible.id]);
      document.setHeaderVariable('\$INSUNITS', '4');
      expect(document.headerVariables['\$INSUNITS'], '4');
      document.invalidateCaches();
      expect(document.queryVisible(const Bounds2(-1, -1, 6, 6)), [visible.id]);
      expect(document.queryVisible(const Bounds2(20, 20, 21, 21)), isEmpty);
    });

    test('a zero-size POINT is still returned by a window query', () {
      final document = CadDocument();
      final point = document.addEntity(
        const PointEntity(id: 0, position: Vec2(5, 5)),
      );
      expect(document.queryVisible(const Bounds2(0, 0, 10, 10)), [point.id]);
      expect(document.queryVisible(const Bounds2(20, 20, 30, 30)), isEmpty);
    });

    test('a missing layer stays plottable and editable', () {
      final document = CadDocument();
      expect(document.isLayerPlottable('Notes'), isTrue);
      expect(document.isLayerEditable('Notes'), isTrue);

      document.putLayer(const LayerDef(name: 'Notes', plottable: false));
      expect(document.isLayerPlottable('Notes'), isFalse);

      document.putLayer(const LayerDef(name: 'Ice', frozen: true));
      expect(document.isLayerPlottable('Ice'), isFalse);
      expect(document.isLayerEditable('Ice'), isFalse);
    });

    test('a hidden entity or missing id cannot invent a pick or a remove', () {
      final document = CadDocument();
      const hidden = LineEntity(
        id: 1,
        props: EntityProps(visible: false),
        start: Vec2.zero(),
        end: Vec2(10, 0),
      );
      expect(document.isSelectable(hidden), isFalse);
      expect(document.removeEntity(99), isNull);
      expect(document.entity(99), isNull);
    });

    test('a locked layer can still be selected', () {
      final document = CadDocument()
        ..putLayer(const LayerDef(name: 'Lock', locked: true));
      const line = LineEntity(
        id: 1,
        props: EntityProps(layer: 'Lock'),
        start: Vec2.zero(),
        end: Vec2(10, 0),
      );
      expect(document.isLayerEditable('Lock'), isFalse);
      expect(document.isSelectable(line), isTrue);
    });

    test('a missing id cannot invent an owner', () {
      final document = CadDocument();
      expect(document.ownerOf(99), isNull);
      document.registerImportedEntity(
        const LineEntity(id: 1, start: Vec2.zero(), end: Vec2(4, 0)),
      );
      expect(document.ownerOf(1), isNull);
    });

    test('a missing owner cannot invent a draw-order index', () {
      final document = CadDocument();
      expect(document.entityIndexOf(99), isNull);
      document.registerImportedEntity(
        const LineEntity(id: 1, start: Vec2.zero(), end: Vec2(4, 0)),
      );
      expect(document.entityIndexOf(1), isNull);
    });

    test('a missing id cannot invent a replacement', () {
      final document = CadDocument();
      expect(
        document.replaceEntity(
          const LineEntity(id: 99, start: Vec2.zero(), end: Vec2(4, 0)),
        ),
        isNull,
      );
      expect(document.entity(99), isNull);
      expect(document.entities, isEmpty);
    });

    test('an orphan import cannot invent a spatial hit after reindex', () {
      final document = CadDocument()
        ..registerImportedEntity(
          const LineEntity(id: 1, start: Vec2.zero(), end: Vec2(4, 0)),
        )
        ..reindex();
      expect(document.queryVisible(const Bounds2(-1, -1, 5, 1)), isEmpty);
      expect(document.entity(1), isNotNull);
    });

    test('a missing block cannot invent members or emission', () {
      final document = CadDocument();
      expect(document.entityIdsOf('NOPE'), isNull);
      expect(document.entitiesOf('NOPE'), isEmpty);

      final sink = PolylineSink();
      document.emitBlock('NOPE', const EmitContext(tolerance: 0.1), sink);
      expect(sink.isEmpty, isTrue);
    });

    test('an emit query drops off-screen block members, not points', () {
      final document = CadDocument();
      document.addEntity(
        const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(4, 0)),
        blockName: 'CELL',
      );
      document
        ..addEntity(
          const LineEntity(id: 0, start: Vec2(1e6, 0), end: Vec2(1e6 + 4, 0)),
          blockName: 'CELL',
        )
        ..addEntity(
          const PointEntity(id: 0, position: Vec2(2, 2)),
          blockName: 'CELL',
        );

      final sink = PolylineSink();
      document.emitBlock(
        'CELL',
        EmitContext(
          tolerance: 0.1,
          blocks: document,
          query: const Bounds2(-10, -10, 10, 10),
        ),
        sink,
      );
      expect(sink.polylines, hasLength(1));
      expect(sink.polylines.single, [0, 0, 4, 0]);
      // A POINT has a zero-size box, which no window query can match; it must
      // still be emitted or it would vanish from every scene.
      expect(sink.points, hasLength(1));
    });

    test('a missing or colliding name cannot invent a rename', () {
      final document = CadDocument()
        ..putBlock(const BlockRecord(name: 'DOOR'))
        ..putBlock(const BlockRecord(name: 'LEAF'));

      expect(document.renameBlock('DOOR', ''), isFalse);
      expect(document.renameBlock('DOOR', 'DOOR'), isFalse);
      expect(document.renameBlock('NOPE', 'NEXT'), isFalse);
      expect(document.renameBlock('DOOR', 'LEAF'), isFalse);
      expect(document.removeBlock('NOPE'), isNull);
      expect(document.removeLayout('NOPE'), isFalse);
      expect(document.blocks.containsKey('DOOR'), isTrue);
    });
  });

  group('block edit target', () {
    test('a named block replaces the layout until the layout changes', () {
      final document = CadDocument()
        ..addLayout(
          const Layout(
            name: 'Sheet',
            blockName: '*Paper_Space',
            paperWidth: 297,
            paperHeight: 210,
          ),
        )
        ..setActiveLayout('Sheet')
        ..addEntity(
          const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(10, 0)),
          blockName: 'PART',
        )
        ..putBlock(const BlockRecord(name: '*U1', isAnonymous: true));

      expect(document.extents.width, greaterThan(200));
      expect(document.setEditedBlock('*U1'), isFalse);
      expect(document.setEditedBlock('*Paper_Space'), isFalse);
      expect(document.setEditedBlock('missing'), isFalse);
      expect(document.setEditedBlock('part'), isTrue);
      expect(document.editedBlockName, 'PART');
      expect(document.currentBlockName, 'PART');
      expect(document.extents.maxX, lessThan(50));

      expect(document.setActiveLayout('Model'), isTrue);
      expect(document.isEditingBlock, isFalse);
      expect(document.currentBlockName, document.modelSpaceBlockName);
    });

    test('extents frame the members, not a distant base point', () {
      // DWG blocks often keep their members in world coordinates while the
      // base point stays at the origin. Opening such a block must not frame
      // the empty space between the two.
      final document = CadDocument()
        ..addEntity(
          const LineEntity(
            id: 0,
            start: Vec2(1000000, 200000),
            end: Vec2(1000100, 200100),
          ),
          blockName: 'WORLD',
        );

      expect(document.setEditedBlock('WORLD'), isTrue);
      final extents = document.extents;
      expect(extents.minX, closeTo(1000000, 1e-6));
      expect(extents.minY, closeTo(200000, 1e-6));
      expect(extents.maxX, closeTo(1000100, 1e-6));
      expect(extents.maxY, closeTo(200100, 1e-6));
    });

    test('renaming or deleting the open block keeps the target honest', () {
      final document = CadDocument()
        ..addEntity(
          const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(4, 0)),
          blockName: 'PART',
        );
      expect(document.setEditedBlock('PART'), isTrue);
      expect(document.renameBlock('PART', 'LEAF'), isTrue);
      expect(document.editedBlockName, 'LEAF');
      expect(document.removeBlock('LEAF'), isNotNull);
      expect(document.isEditingBlock, isFalse);
      expect(document.currentBlockName, document.modelSpaceBlockName);
    });
  });
}
