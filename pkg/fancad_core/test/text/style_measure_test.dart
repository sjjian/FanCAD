import 'package:fancad_core/src/core.dart';
import 'package:fancad_test/fancad_test.dart';
import 'package:test/test.dart';

/// Two glyphs of different advances, in the font's own units.
ShxFont _wideFont() => ShxFont(
  header: 'AutoCAD-86 unifont 1.0',
  above: 1,
  glyphs: {
    65: const ShxGlyph(
      code: 65,
      name: 'A',
      commands: [
        ShxDraw(to: Vec2(0, 0), penDown: true),
        // maxX 2: an `A` is two em wide at height 1.
        ShxDraw(to: Vec2(2, 1), penDown: true),
      ],
    ),
    66: const ShxGlyph(
      code: 66,
      name: 'B',
      commands: [
        ShxDraw(to: Vec2(0, 0), penDown: true),
        // maxX 0.5: a much narrower `B`.
        ShxDraw(to: Vec2(0.5, 1), penDown: true),
      ],
    ),
  },
);

const _wide = TextStyleDef(name: 'WIDE', fontFamily: 'wide.shx');
const _half = TextStyleDef(
  name: 'HALF',
  fontFamily: 'wide.shx',
  widthFactor: 0.5,
);
const _ttf = TextStyleDef(name: 'NOTE', fontFamily: 'Arial');

EmitContext _context({ShxFontTable shxFonts = const ShxFontTable()}) {
  final document = drawing(textStyles: const [_wide, _half, _ttf]);
  return document.emitContext(
    tolerance: 0.1,
    shxFonts: shxFonts,
    // The TTF fallback measures one em per character, so 2× the SHX face.
    measureWidth: (text, height) => text.length * height,
  );
}

void main() {
  final fonts = ShxFontTable({'wide': _wideFont()});

  group('EmitContext.measureFor', () {
    test('a SHX style measures with its own advances', () {
      final measure = _context(shxFonts: fonts).measureFor('WIDE');
      expect(measure('AA', 10), closeTo(40, 1e-9));
      expect(measure('AB', 10), closeTo(25, 1e-9));
    });

    test('the style width factor scales the advance', () {
      final measure = _context(shxFonts: fonts).measureFor('HALF');
      expect(measure('AA', 10), closeTo(20, 1e-9));
    });

    test('a style without a loaded face keeps the TTF measure', () {
      final context = _context();
      expect(context.measureFor('WIDE')('AA', 10), closeTo(20, 1e-9));
      expect(context.measureFor('Standard')('AA', 10), closeTo(20, 1e-9));
      expect(context.measureFor('NOTE')('AA', 10), closeTo(20, 1e-9));
    });

    test('CJK text leaves a stroke face for the TTF measure', () {
      final measure = _context(shxFonts: fonts).measureFor('WIDE');
      expect(measure('開', 10), closeTo(10, 1e-9));
      expect(measure('A開', 10), closeTo(20, 1e-9));
    });
  });

  group('MTEXT wrapping', () {
    const entity = MTextEntity(
      id: 1,
      position: Vec2.zero(),
      content: 'AAAA',
      height: 10,
      rectangleWidth: 45,
      styleName: 'WIDE',
    );

    test('the style face decides where a column breaks', () {
      final context = _context(shxFonts: fonts);
      final shxRuns = MTextLayout(
        measureWidth: context.measureFor('WIDE'),
      ).layout(entity);
      final ttfRuns = MTextLayout(
        measureWidth: context.measureFor('Standard'),
      ).layout(entity);

      expect(shxRuns.map((run) => run.text), ['AA', 'AA']);
      expect(ttfRuns.map((run) => run.text), ['AAAA']);
    });

    test('emission lays the wrapped lines on separate rows', () {
      final sink = PolylineSink();
      entity.emit(_context(shxFonts: fonts), sink);

      expect(sink.texts, isEmpty, reason: 'a loaded SHX face is stroked');
      final rows = sink.polylines
          .map((xy) => xy[1])
          .toSet();
      expect(rows, hasLength(2));
    });

    test('without a loaded face the run stays on the TTF path', () {
      final sink = PolylineSink();
      entity.emit(_context(), sink);

      expect(sink.polylines, isEmpty);
      expect(sink.texts.single.text, 'AAAA');
    });
  });
}
