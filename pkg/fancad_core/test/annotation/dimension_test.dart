import 'dart:math' as math;
import 'dart:typed_data';

import 'package:fancad_core/src/core.dart';
import 'package:test/test.dart';

void main() {
  const graphics = DimensionGraphics();
  const context = EmitContext(tolerance: 0.1);

  test('a vertical aligned fallback follows the dimension line', () {
    final sink = PolylineSink();
    graphics.emit(
      const DimensionEntity(
        id: 1,
        definitionPoints: [Vec2(0, 10), Vec2(0, 0)],
        textPosition: Vec2(4, 5),
        measurement: 10,
        overrideText: r'{\F宋体|c134;型材1}',
        dimensionType: 129,
      ),
      context,
      sink,
    );
    expect(sink.texts.single.text, '型材1');
    expect(sink.texts.single.rotation, closeTo(math.pi / 2, 1e-12));
  });

  test('aligned fallback text on a leftward line is not drawn upside-down', () {
    final sink = PolylineSink();
    graphics.emit(
      const DimensionEntity(
        id: 1,
        definitionPoints: [Vec2(10, 0), Vec2.zero()],
        textPosition: Vec2(5, 4),
        measurement: 10,
        overrideText: '10',
        dimensionType: 1,
      ),
      context,
      sink,
    );
    expect(sink.texts.single.rotation, closeTo(0, 1e-12));
  });

  test('a short definition list only emits the measurement text', () {
    final sink = PolylineSink();
    graphics.emit(
      const DimensionEntity(id: 1, measurement: 4, overrideText: 'note'),
      context,
      sink,
    );
    expect(sink.polylines, isEmpty);
    expect(sink.fills, isEmpty);
    expect(sink.texts.single.text, 'note');
  });

  test('a blank override hides the text on every family', () {
    final sink = PolylineSink();
    graphics.emit(
      const DimensionEntity(
        id: 1,
        definitionPoints: [Vec2.zero(), Vec2(8, 0)],
        overrideText: ' ',
      ),
      context,
      sink,
    );
    expect(sink.texts, isEmpty);
    expect(sink.polylines, isNotEmpty);
  });

  test(
    'radius and diameter share a chord but only diameter crosses the centre',
    () {
      const circle = CircleEntity(id: 1, center: Vec2.zero(), radius: 10);
      final radius = DimensionOperations.radiusDimension(
        circle,
        const Vec2(10, 0),
      )!;
      final diameter = DimensionOperations.diameterDimension(
        circle,
        const Vec2(10, 0),
      )!;

      final radiusSink = PolylineSink();
      graphics.emit(radius, context, radiusSink);
      expect(radiusSink.texts.single.text, 'R10.00');
      expect(radiusSink.fills, hasLength(1));
      expect(
        radiusSink.polylines.any(
          _isSegment(const Vec2.zero(), const Vec2(10, 0)),
        ),
        isTrue,
      );
      expect(
        radiusSink.polylines.any(
          _isSegment(const Vec2.zero(), const Vec2(-10, 0)),
        ),
        isFalse,
      );

      final diameterSink = PolylineSink();
      graphics.emit(diameter, context, diameterSink);
      expect(diameterSink.texts.single.text, 'Ø20.00');
      expect(
        diameterSink.polylines.any(
          _isSegment(const Vec2.zero(), const Vec2(10, 0)),
        ),
        isTrue,
      );
      expect(
        diameterSink.polylines.any(
          _isSegment(const Vec2.zero(), const Vec2(-10, 0)),
        ),
        isTrue,
      );
    },
  );

  test('an angular dimension draws two legs and a sector arc, not arrows', () {
    final dim = DimensionOperations.angularDimension(
      const Vec2.zero(),
      const Vec2(10, 0),
      const Vec2(0, 10),
      const Vec2(4, 4),
    )!;
    final sink = PolylineSink();
    graphics.emit(dim, context, sink);

    expect(sink.texts.single.text, '90.00°');
    expect(sink.fills, isEmpty);
    expect(
      sink.polylines.any(_isSegment(const Vec2.zero(), const Vec2(10, 0))),
      isTrue,
    );
    expect(
      sink.polylines.any(_isSegment(const Vec2.zero(), const Vec2(0, 10))),
      isTrue,
    );
    expect(
      sink.polylines.any((xy) => xy.length > 6),
      isTrue,
      reason: 'the labelled sector is a discretised arc, not a single chord',
    );
  });

  test('two-point angular falls back to a linear dimension line', () {
    const dim = DimensionEntity(
      id: 1,
      definitionPoints: [Vec2.zero(), Vec2(10, 0)],
      textPosition: Vec2(5, 3),
      measurement: 10,
      dimensionType: 2,
    );
    final sink = PolylineSink();
    graphics.emit(dim, context, sink);
    expect(sink.fills, hasLength(2));
    expect(
      sink.polylines.any(_isSegment(const Vec2(0, 3), const Vec2(10, 3))),
      isTrue,
    );
  });

  test('a 3-point angular uses the last definition as the vertex', () {
    const dim = DimensionEntity(
      id: 1,
      definitionPoints: [Vec2(10, 0), Vec2(0, 10), Vec2.zero()],
      textPosition: Vec2(4, 4),
      measurement: 90,
      overrideText: '<>°',
      dimensionType: 5,
    );
    final sink = PolylineSink();
    graphics.emit(dim, context, sink);
    expect(sink.fills, isEmpty);
    expect(
      sink.polylines.any(_isSegment(Vec2.zero(), const Vec2(10, 0))),
      isTrue,
    );
    expect(
      sink.polylines.any(_isSegment(Vec2.zero(), const Vec2(0, 10))),
      isTrue,
    );
    expect(
      sink.polylines.any((xy) => xy.length > 6),
      isTrue,
      reason: 'the labelled sector is a discretised arc, not a linear chord',
    );
    expect(
      sink.polylines.any(_isSegment(const Vec2(10, 0), const Vec2(0, 10))),
      isFalse,
    );
  });

  test('a DWG-order angular uses the centre as the vertex', () {
    const dim = DimensionEntity(
      id: 1,
      definitionPoints: [Vec2(5, 5), Vec2(10, 0), Vec2(0, 10), Vec2.zero()],
      textPosition: Vec2(4, 4),
      measurement: 90,
      dimensionType: 5,
    );
    final sink = PolylineSink();
    graphics.emit(dim, context, sink);
    expect(
      sink.polylines.any(_isSegment(Vec2.zero(), const Vec2(10, 0))),
      isTrue,
    );
    expect(
      sink.polylines.any(_isSegment(Vec2.zero(), const Vec2(0, 10))),
      isTrue,
    );
    expect(
      sink.polylines.any(_isSegment(Vec2.zero(), const Vec2(5, 5))),
      isFalse,
    );
  });

  test('an X-ordinate draws a vertical dogleg, not a linear dimension', () {
    const dim = DimensionEntity(
      id: 1,
      definitionPoints: [Vec2(8, 3)],
      textPosition: Vec2(12, 10),
      measurement: 8,
      dimensionType: 6 | 64,
    );
    final sink = PolylineSink();
    graphics.emit(dim, context, sink);
    expect(sink.fills, isEmpty);
    expect(
      sink.polylines.any(_isSegment(const Vec2(8, 3), const Vec2(8, 10))),
      isTrue,
    );
    expect(
      sink.polylines.any(_isSegment(const Vec2(8, 10), const Vec2(12, 10))),
      isTrue,
    );
    expect(
      sink.polylines.any(_isSegment(const Vec2(8, 3), const Vec2(12, 10))),
      isFalse,
    );
  });

  test('coincident definition points cannot invent a dimension line', () {
    const graphics = DimensionGraphics();
    const context = EmitContext(tolerance: 0.1);
    final sink = PolylineSink();

    graphics.emit(
      const DimensionEntity(
        id: 1,
        definitionPoints: [Vec2.zero(), Vec2.zero()],
        measurement: 4,
      ),
      context,
      sink,
    );

    expect(sink.polylines, isEmpty);
    expect(sink.fills, isEmpty);
    expect(sink.texts.single.text, '4.00');
  });

  test('an SHX table strokes the measurement instead of TextGeometry', () {
    final sink = PolylineSink();
    const graphics = DimensionGraphics();
    graphics.emit(
      const DimensionEntity(id: 1, measurement: 4, overrideText: 'A'),
      EmitContext(
        tolerance: 0.1,
        shxFonts: ShxFontTable({
          'txt': ShxFont(
            header: 'txt',
            above: 1,
            glyphs: {
              65: const ShxGlyph(
                code: 65,
                name: 'A',
                commands: [
                  ShxDraw(to: Vec2.zero(), penDown: true),
                  ShxDraw(to: Vec2(1, 1), penDown: true),
                ],
              ),
            },
          ),
        }),
      ),
      sink,
    );
    expect(sink.texts, isEmpty);
    expect(sink.polylines, isNotEmpty);
  });

  test('a font-coded override paints the note, not the braces', () {
    final sink = PolylineSink();
    const graphics = DimensionGraphics();
    graphics.emit(
      const DimensionEntity(
        id: 1,
        measurement: 10,
        overrideText: r'{\F宋体|c134;型材1}',
      ),
      const EmitContext(tolerance: 0.1),
      sink,
    );
    expect(sink.texts.single.text, '型材1');
  });

  test('a suppressed override cannot invent dimension text', () {
    final sink = PolylineSink();
    const graphics = DimensionGraphics();
    graphics.emit(
      const DimensionEntity(
        id: 1,
        definitionPoints: [],
        measurement: 4,
        overrideText: ' ',
      ),
      const EmitContext(tolerance: 0.1),
      sink,
    );
    expect(sink.texts, isEmpty);
    expect(sink.polylines, isEmpty);
  });

  test('a rotated DIMLINEAR keeps its dimension line off the axes', () {
    const dim = DimensionEntity(
      id: 1,
      definitionPoints: [Vec2.zero(), Vec2(10, 0), Vec2(5, 4)],
      textPosition: Vec2(5, 4),
      measurement: 10,
      dimensionType: 0,
    );
    final rotated = dim.transformed(
      Mat3.rotationAbout(math.pi / 4, const Vec2.zero()),
    );
    final sink = PolylineSink();
    graphics.emit(rotated, context, sink);
    expect(
      sink.polylines.any((xy) {
        if (xy.length != 4) return false;
        final dx = (xy[2] - xy[0]).abs();
        final dy = (xy[3] - xy[1]).abs();
        return dx > 1 && dy > 1;
      }),
      isTrue,
      reason: 'the dimension line should stay at 45°, not snap to X or Y',
    );
    expect(rotated.measurement, closeTo(10, 1e-9));
  });
}

bool Function(Float64List xy) _isSegment(Vec2 a, Vec2 b) {
  return (xy) {
    if (xy.length != 4) return false;
    final p = Vec2(xy[0], xy[1]);
    final q = Vec2(xy[2], xy[3]);
    return (p.distanceTo(a) < 1e-9 && q.distanceTo(b) < 1e-9) ||
        (p.distanceTo(b) < 1e-9 && q.distanceTo(a) < 1e-9);
  };
}
