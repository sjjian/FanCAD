import 'package:fancad_core/src/io/dwg/dwg_document.dart';
import 'package:fancad_core/src/io/dwg/model.dart';
import 'package:fancad_core/src/model/entity/entity.dart';
import 'package:test/test.dart';

void main() {
  test('a DWG SORTENTSTABLE reorders the block it owns', () {
    final drawing = DwgDrawing(
      version: 2000,
      objectCount: 1,
      entities: const [
        DwgEntity(
          handle: 10,
          type: 0x13,
          typeName: 'LINE',
          values: [0, 0, 0, 1, 0, 0],
        ),
        DwgEntity(
          handle: 11,
          type: 0x13,
          typeName: 'LINE',
          values: [100, 0, 0, 101, 0, 0],
        ),
        DwgEntity(
          handle: 12,
          type: 0x13,
          typeName: 'LINE',
          values: [200, 0, 0, 201, 0, 0],
        ),
      ],
      counts: const {},
      layers: const {},
      blocks: const {
        1: DwgBlock(handle: 1, name: '*Model_Space', baseX: 0, baseY: 0),
      },
      imageDefs: const {},
      otherObjects: const {
        5: DwgObject(
          handle: 5,
          type: 0,
          typeName: 'SORTENTSTABLE',
          values: {
            'num_ents': 3,
            'sort_ents': [30, 10, 20],
            'block_owner': 1,
            'ents': [10, 11, 12],
          },
        ),
      },
    );

    final document = dwgToDocument(drawing);
    final lines = document
        .entitiesOf(document.modelSpaceBlockName)
        .whereType<LineEntity>()
        .toList();
    // Sort keys 30/10/20 put the x=100 line first, then x=200, then x=0.
    expect([for (final line in lines) line.start.x], [100, 200, 0]);
  });

  test('a sort table for another block leaves this one alone', () {
    final drawing = DwgDrawing(
      version: 2000,
      objectCount: 1,
      entities: const [
        DwgEntity(
          handle: 10,
          type: 0x13,
          typeName: 'LINE',
          values: [0, 0, 0, 1, 0, 0],
        ),
        DwgEntity(
          handle: 11,
          type: 0x13,
          typeName: 'LINE',
          values: [100, 0, 0, 101, 0, 0],
        ),
      ],
      counts: const {},
      layers: const {},
      blocks: const {
        1: DwgBlock(handle: 1, name: '*Model_Space', baseX: 0, baseY: 0),
      },
      imageDefs: const {},
      otherObjects: const {
        5: DwgObject(
          handle: 5,
          type: 0,
          typeName: 'SORTENTSTABLE',
          values: {
            'num_ents': 2,
            'sort_ents': [99, 98],
            'block_owner': 77,
            'ents': [10, 11],
          },
        ),
      },
    );

    final document = dwgToDocument(drawing);
    expect(
      [
        for (final line
            in document
                .entitiesOf(document.modelSpaceBlockName)
                .whereType<LineEntity>())
          line.start.x,
      ],
      [0, 100],
    );
  });
}
