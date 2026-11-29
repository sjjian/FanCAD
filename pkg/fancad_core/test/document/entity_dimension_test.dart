import 'dart:math' as math;

import 'package:fancad_core/src/core.dart';
import 'package:test/test.dart';

void main() {
  test('an out-of-range dimension grip cannot invent a definition point', () {
    const dim = DimensionEntity(
      id: 1,
      definitionPoints: [Vec2.zero(), Vec2(4, 0)],
      textPosition: Vec2(2, 2),
      measurement: 4,
    );
    expect(dim.withGrip(-1, const Vec2(1, 1)), same(dim));
    expect(dim.withGrip(99, const Vec2(1, 1)), same(dim));
  });

  test('fewer than two definition points cannot invent a measurement', () {
    expect(DimensionEntity.measuredLength(const [], 0), 0);
    expect(DimensionEntity.measuredLength(const [Vec2.zero()], 0), 0);
  });

  test('explode applies the dimension block transform to its members', () {
    final document = CadDocument();
    document.addEntity(
      const LineEntity(id: 1, start: Vec2.zero(), end: Vec2(1, 0)),
      blockName: r'*D1',
    );
    const dim = DimensionEntity(
      id: 2,
      blockName: r'*D1',
      definitionPoints: [Vec2.zero(), Vec2(10, 0)],
      textPosition: Vec2(5, 2),
      measurement: 10,
      blockTranslation: Vec2(10, 20),
      blockScale: Vec2(2, 2),
    );

    final line = dim.explode(document).whereType<LineEntity>().single;
    expect(line.id, 0);
    expect(line.start, const Vec2(10, 20));
    expect(line.end, const Vec2(12, 20));
  });

  test('a *D block of strokes still shows the measurement', () {
    final document = CadDocument();
    document.addEntity(
      const LineEntity(id: 1, start: Vec2.zero(), end: Vec2(10, 0)),
      blockName: r'*D$1',
    );
    document.addEntity(
      const DimensionEntity(
        id: 2,
        blockName: r'*D$1',
        textPosition: Vec2(5, 2),
        measurement: 10,
        overrideText: '25',
      ),
    );

    final sink = PolylineSink();
    document.entities.last.emit(document.emitContext(tolerance: 0.1), sink);
    expect(sink.polylines, isNotEmpty);
    expect(sink.texts.single.text, '25');
    expect(sink.texts.single.origin, const Vec2(5, 2));
  });

  test('a *D block that already drew MTEXT cannot invent a second label', () {
    final document = CadDocument();
    document.addEntity(
      const MTextEntity(id: 1, position: Vec2(5, 2), content: '40', height: 35),
      blockName: r'*D$1',
    );
    document.addEntity(
      const DimensionEntity(
        id: 2,
        blockName: r'*D$1',
        textPosition: Vec2(5, 2),
        measurement: 10,
        overrideText: '25',
      ),
    );

    final sink = PolylineSink();
    document.entities.last.emit(document.emitContext(tolerance: 0.1), sink);
    expect(sink.texts, hasLength(1));
    expect(sink.texts.single.text, '40');
  });

  test(
    'a dimension keeps its SHX block label without adding fallback text',
    () {
      const blockName = r'*D$1';
      const label = MTextEntity(
        id: 1,
        position: Vec2(5, 2),
        content: 'A',
        height: 1,
        styleName: 'Stroke',
      );
      const dimension = DimensionEntity(
        id: 3,
        blockName: blockName,
        overrideText: '25',
        textPosition: Vec2(5, 2),
        measurement: 10,
      );
      final document =
          CadDocument(
              textStyles: const {
                'Stroke': TextStyleDef(
                  name: 'Stroke',
                  fontFamily: 'stroke.shx',
                ),
              },
            )
            ..addEntity(label, blockName: blockName)
            ..addEntity(
              const LineEntity(id: 2, start: Vec2.zero(), end: Vec2(10, 0)),
              blockName: blockName,
            );
      final context = document.emitContext(
        tolerance: 0.1,
        shxFonts: ShxFontTable({
          'stroke': ShxFont(
            header: 'AutoCAD-86 unifont 1.0',
            glyphs: const {
              65: ShxGlyph(
                code: 65,
                name: 'A',
                commands: [ShxDraw(to: Vec2(1, 1), penDown: true)],
              ),
            },
          ),
        }),
      );
      final sink = PolylineSink();
      dimension.emit(context, sink);
      expect(sink.polylines, hasLength(2));
      expect(sink.texts, isEmpty);

      final clipped = PolylineSink();
      dimension.emit(
        context.withQuery(const Bounds2(0, -0.1, 10, 0.1)),
        clipped,
      );
      expect(clipped.polylines, hasLength(1));
      expect(clipped.texts, isEmpty);
    },
  );

  test('a *D block is placed by the dimension block translation', () {
    final document = CadDocument()
      ..putBlock(const BlockRecord(name: r'*D$1', isAnonymous: true))
      ..addEntity(
        const LineEntity(id: 1, start: Vec2(1000, -500), end: Vec2(1025, -500)),
        blockName: r'*D$1',
      );
    final dim = DimensionEntity(
      id: 2,
      blockName: r'*D$1',
      definitionPoints: const [Vec2(0, 0), Vec2(25, 0)],
      textPosition: const Vec2(12, 4),
      measurement: 25,
      blockTranslation: const Vec2(-1000, 500),
    );
    final stored = document.addEntity(dim, blockName: 'PART');
    final box = stored.computeBounds(blocks: document);
    expect(box.minX, greaterThan(-1));
    expect(box.maxX, lessThan(40));
    expect(box.minY, greaterThan(-1));
    expect(box.maxY, lessThan(40));

    final insert = const InsertEntity(
      id: 3,
      blockName: 'PART',
      position: Vec2(747112, -299675),
      scale: Vec2(2, 2),
    );
    final placed = insert.computeBounds(blocks: document);
    expect(placed.width, lessThan(200));
    expect(placed.height, lessThan(200));

    final sink = PolylineSink();
    dim.emit(document.emitContext(tolerance: 0.1), sink);
    expect(sink.polylines.single[0], closeTo(0, 1e-9));
    expect(sink.polylines.single[1], closeTo(0, 1e-9));
    expect(sink.polylines.single[2], closeTo(25, 1e-9));
    expect(sink.polylines.single[3], closeTo(0, 1e-9));
  });

  test('a *D block rotation is applied before the translation', () {
    final document = CadDocument()
      ..putBlock(const BlockRecord(name: r'*D$1', isAnonymous: true))
      ..addEntity(
        const LineEntity(id: 1, start: Vec2(10, 0), end: Vec2(0, 0)),
        blockName: r'*D$1',
      );
    final dim = DimensionEntity(
      id: 2,
      blockName: r'*D$1',
      textPosition: const Vec2.zero(),
      measurement: 10,
      blockTranslation: const Vec2(3, 4),
      blockRotation: math.pi / 2,
    );
    document.addEntity(dim);
    final sink = PolylineSink();
    dim.emit(document.emitContext(tolerance: 0.1), sink);
    final xy = sink.polylines.single;
    expect(xy[0], closeTo(3, 1e-9));
    expect(xy[1], closeTo(14, 1e-9));
    expect(xy[2], closeTo(3, 1e-9));
    expect(xy[3], closeTo(4, 1e-9));
  });

  test('a dimension override substitutes the measured value', () {
    const dim = DimensionEntity(
      id: 1,
      definitionPoints: [Vec2.zero(), Vec2(10, 0)],
      measurement: 10,
      overrideText: 'L=<>',
    );
    expect(dim.displayText, 'L=10.00');
    expect(dim.formatMeasurement(0), 'L=10');
    expect(dim.formatMeasurement(20), 'L=10.00000000');
    final dragged = dim.withGrip(2, const Vec2(5, 4));
    expect(dragged.textPosition, const Vec2(5, 4));
  });

  test('scaling an angular dimension does not scale the degrees', () {
    final dim = DimensionOperations.angularDimension(
      const Vec2.zero(),
      const Vec2(10, 0),
      const Vec2(0, 10),
      const Vec2(4, 4),
    )!;
    expect(dim.measurement, closeTo(90, 1e-9));
    final scaled = dim.transformed(const Mat3.scaling(2, 2));
    expect(scaled.measurement, closeTo(90, 1e-9));
    final gripped = dim.withGrip(2, const Vec2(-10, 0));
    expect(gripped.measurement, closeTo(180, 1e-9));
  });

  test('rotating a DIMLINEAR keeps the projected length', () {
    const dim = DimensionEntity(
      id: 1,
      definitionPoints: [Vec2.zero(), Vec2(10, 3), Vec2(5, 8)],
      textPosition: Vec2(5, 8),
      measurement: 10,
      dimensionType: 0,
    );
    expect(
      DimensionEntity.measuredLength(dim.definitionPoints, 0),
      closeTo(10, 1e-9),
    );
    final rotated = dim.transformed(
      Mat3.rotationAbout(math.pi / 4, const Vec2.zero()),
    );
    expect(rotated.measurement, closeTo(10, 1e-9));
    expect(rotated.blockName, isEmpty);
  });
}
