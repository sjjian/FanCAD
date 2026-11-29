import 'package:fancad_core/src/core.dart';
import 'package:fancad_test/fancad_test.dart';
import 'package:test/test.dart';

ShxFont _shapeFont() => ShxFont(
  header: 'AutoCAD-86 shapes 1.0',
  above: 1,
  glyphs: {
    131: const ShxGlyph(
      code: 131,
      name: 'ARROW',
      commands: [
        ShxDraw(to: Vec2(0, 0), penDown: true),
        ShxDraw(to: Vec2(1, 0), penDown: true),
      ],
    ),
  },
);

void main() {
  test('a SHAPE glyph strokes at its position and size', () {
    final font = _shapeFont();
    final glyph = font.glyph(131)!;
    final strokes = font.layoutGlyph(
      glyph,
      origin: const Vec2(10, 20),
      height: 2,
      rotation: 0,
    );
    expect(strokes, hasLength(1));
    expect(strokes.single.first, const Vec2(10, 20));
    expect(strokes.single.last, const Vec2(12, 20));
  });

  test('SHAPE rotates and slants the glyph', () {
    final font = _shapeFont();
    final glyph = font.glyph(131)!;
    final rotated = font.layoutGlyph(
      glyph,
      origin: const Vec2(10, 20),
      height: 2,
      rotation: 1.5707963267948966,
    );
    expect(rotated.single.last.x, closeTo(10, 1e-9));
    expect(rotated.single.last.y, closeTo(22, 1e-9));

    final slanted = font.layoutGlyph(
      glyph,
      origin: Vec2.zero(),
      height: 1,
      obliqueAngle: 0.7853981633974483,
    );
    expect(slanted.single.last.x, closeTo(1, 1e-9));
  });

  test('SHAPE emits strokes when its shape file is loaded', () {
    final document = drawing(
      entities: const [
        ShapeEntity(
          id: 0,
          position: Vec2(5, 6),
          size: 2,
          shapeNumber: 131,
          styleName: 'SHAPES',
        ),
      ],
      textStyles: const [
        TextStyleDef(name: 'SHAPES', fontFamily: 'ltypeshp.shx'),
      ],
    );
    final entity = document.entities.single as ShapeEntity;
    final sink = PolylineSink();
    entity.emit(
      document.emitContext(
        tolerance: 0.1,
        shxFonts: ShxFontTable({'ltypeshp': _shapeFont()}),
      ),
      sink,
    );
    expect(sink.polylines, hasLength(1));
    expect(sink.polylines.single[0], 5);
    expect(sink.polylines.single[1], 6);
    expect(sink.polylines.single[4], closeTo(7, 1e-9));
    expect(sink.polylines.single[5], 6);
  });

  test('SHAPE stays silent when no shape file is loaded', () {
    final document = drawing(
      entities: const [
        ShapeEntity(id: 0, position: Vec2(5, 6), shapeNumber: 131),
      ],
    );
    final entity = document.entities.single as ShapeEntity;
    final sink = PolylineSink();
    entity.emit(document.emitContext(tolerance: 0.1), sink);
    expect(sink.polylines, isEmpty);
  });

  test('a mirrored slanted SHAPE reflects its shear too', () {
    final font = ShxFont(
      header: 'AutoCAD-86 shapes 1.0',
      above: 1,
      glyphs: {
        1: const ShxGlyph(
          code: 1,
          name: 'DIAGONAL',
          commands: [
            ShxDraw(to: Vec2(0, 0), penDown: true),
            ShxDraw(to: Vec2(1, 1), penDown: true),
          ],
        ),
      },
    );
    const shape = ShapeEntity(
      id: 0,
      position: Vec2.zero(),
      size: 1,
      obliqueAngle: 0.5,
      shapeNumber: 1,
      styleName: 'SHAPES',
    );
    final document = drawing(
      entities: const [shape],
      textStyles: const [
        TextStyleDef(name: 'SHAPES', fontFamily: 'ltypeshp.shx'),
      ],
    );
    final context = document.emitContext(
      tolerance: 0.1,
      shxFonts: ShxFontTable({'ltypeshp': font}),
    );
    final original = PolylineSink();
    shape.emit(context, original);
    final mirrored = PolylineSink();
    shape.transformed(const Mat3(1, 0, 0, -1, 0, 0)).emit(context, mirrored);

    final before = original.polylines.single;
    final after = mirrored.polylines.single;
    for (var i = 0; i < before.length; i += 2) {
      expect(after[i], closeTo(before[i], 1e-9));
      expect(after[i + 1], closeTo(-before[i + 1], 1e-9));
    }
  });

  test('a mirrored SHAPE keeps its glyph coherent', () {
    const shape = ShapeEntity(
      id: 0,
      position: Vec2(10, 20),
      size: 2,
      shapeNumber: 131,
      styleName: 'SHAPES',
    );
    final document = drawing(
      entities: [shape],
      textStyles: const [
        TextStyleDef(name: 'SHAPES', fontFamily: 'ltypeshp.shx'),
      ],
    );
    final mirrored = shape.transformed(const Mat3(1, 0, 0, -1, 0, 0));
    final sink = PolylineSink();
    mirrored.emit(
      document.emitContext(
        tolerance: 0.1,
        shxFonts: ShxFontTable({'ltypeshp': _shapeFont()}),
      ),
      sink,
    );
    expect(mirrored.position, const Vec2(10, -20));
    final stroke = sink.polylines.single;
    expect(stroke[stroke.length - 2], closeTo(12, 1e-9));
    expect(stroke[stroke.length - 1], closeTo(-20, 1e-9));
  });

  test('rotated SHAPE bounds contain the emitted glyph', () {
    const shape = ShapeEntity(
      id: 0,
      position: Vec2(10, 20),
      size: 2,
      rotation: 1.5707963267948966,
      shapeNumber: 131,
      styleName: 'SHAPES',
    );
    final document = drawing(
      entities: [shape],
      textStyles: const [
        TextStyleDef(name: 'SHAPES', fontFamily: 'ltypeshp.shx'),
      ],
    );
    final sink = PolylineSink();
    shape.emit(
      document.emitContext(
        tolerance: 0.1,
        shxFonts: ShxFontTable({'ltypeshp': _shapeFont()}),
      ),
      sink,
    );
    final end = Vec2(
      sink.polylines.single[sink.polylines.single.length - 2],
      sink.polylines.single[sink.polylines.single.length - 1],
    );
    final bounds = shape.computeBounds();
    expect(bounds.containsPoint(end.x, end.y), isTrue);
  });
}
