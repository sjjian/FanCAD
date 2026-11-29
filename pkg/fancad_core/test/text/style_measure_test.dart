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

/// A big font keyed by Unicode directly, so the test does not depend on a
/// code page table. Real big fonts are keyed by GBK/Big5 codes.
ShxFont _bigFont() => ShxFont(
  header: 'AutoCAD-86 bigfont 1.0',
  above: 48,
  mode: 2,
  glyphs: {
    0x4E2D: const ShxGlyph(
      code: 0x4E2D,
      name: '中',
      commands: [
        ShxDraw(to: Vec2(0, 0), penDown: true),
        ShxDraw(to: Vec2(48, 0), penDown: true),
      ],
      advance: 48,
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
    measureWidth: (text, height, _) => text.length * height,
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

    test('a mixed run measures its stroke and fallback slices', () {
      final measure = _context(shxFonts: fonts).measureFor('WIDE');
      // 開 has no glyph here, so it takes the TTF measure (one em).
      expect(measure('開', 10), closeTo(10, 1e-9));
      // A stays on the SHX face (two em wide), 開 falls back.
      expect(measure('A開', 10), closeTo(30, 1e-9));
    });
  });

  group('MTEXT wrapping', () {
    // Two words: the SHX face (20 per A) wraps them, the TTF face (10 per
    // character) fits both on one line. A word wider than the column is not a
    // wrap point, so the fixture uses a space.
    const entity = MTextEntity(
      id: 1,
      position: Vec2.zero(),
      content: 'AA AA',
      height: 10,
      rectangleWidth: 50,
      styleName: 'WIDE',
    );

    test('the style face decides where a column breaks', () {
      final context = _context(shxFonts: fonts);
      final shxRuns = MTextLayout(
        measureWidth: context.measureRuns('WIDE'),
      ).layout(entity);
      final ttfRuns = MTextLayout(
        measureWidth: context.measureRuns('Standard'),
      ).layout(entity);

      expect(shxRuns.map((run) => run.text), ['AA', 'AA']);
      expect(ttfRuns.map((run) => run.text), ['AA AA']);
    });

    test('emission lays the wrapped lines on separate rows', () {
      final sink = PolylineSink();
      entity.emit(_context(shxFonts: fonts), sink);

      expect(sink.texts, isEmpty, reason: 'a loaded SHX face is stroked');
      final rows = sink.polylines.map((xy) => xy[1]).toSet();
      expect(rows, hasLength(2));
    });

    test('without a loaded face the run stays on the TTF path', () {
      final sink = PolylineSink();
      entity.emit(_context(), sink);

      expect(sink.polylines, isEmpty);
      expect(sink.texts.single.text, 'AA AA');
    });

    test('a stroked line hangs below the attachment point', () {
      const single = MTextEntity(
        id: 1,
        position: Vec2.zero(),
        content: 'A',
        height: 10,
        styleName: 'WIDE',
      );
      final sink = PolylineSink();
      single.emit(_context(), sink);
      single.emit(_context(shxFonts: fonts), sink);

      // The line is drawn from its top edge down to the baseline, the same box
      // the TTF path paints into. It used to sit a full cap height higher.
      final ys = [
        for (final xy in sink.polylines)
          for (var i = 1; i < xy.length; i += 2) xy[i],
      ];
      expect(ys.reduce((a, b) => a > b ? a : b), closeTo(0, 1e-9));
      expect(ys.reduce((a, b) => a < b ? a : b), closeTo(-10, 1e-9));
    });
  });

  group('mixed runs', () {
    test('an unmapped character keeps its own slice and the rest strokes', () {
      final document = drawing(
        textStyles: const [
          TextStyleDef(
            name: 'CHINA',
            fontFamily: 'wide.shx',
            bigFontFamily: 'big.shx',
          ),
        ],
      );
      final context = document.emitContext(
        tolerance: 0.1,
        shxFonts: ShxFontTable({'wide': _wideFont(), 'big': _bigFont()}),
        // One em per character, so the fallback slice measures 10.
        measureWidth: (text, height, _) => text.length * height,
      );
      const entity = MTextEntity(
        id: 1,
        position: Vec2.zero(),
        content: 'A開A',
        height: 10,
        styleName: 'CHINA',
      );
      final sink = PolylineSink();
      entity.emit(context, sink);

      expect(sink.polylines, isNotEmpty, reason: 'the A slices still stroke');
      expect(sink.texts.map((text) => text.text), ['開']);
      // A is two em wide, so the fallback slice starts 20 units in.
      expect(sink.texts.single.origin.x, closeTo(20, 1e-9));
      expect(
        context.measureFor('CHINA')('A開A', 10),
        closeTo(20 + 10 + 20, 1e-9),
      );
    });

    test('a big font named as the main face draws CJK', () {
      final document = drawing(
        textStyles: const [TextStyleDef(name: 'CJK', fontFamily: 'big.shx')],
      );
      final context = document.emitContext(
        tolerance: 0.1,
        shxFonts: ShxFontTable({'big': _bigFont()}),
      );
      final sink = PolylineSink();
      const TextEntity(
        id: 1,
        position: Vec2.zero(),
        content: '中',
        height: 10,
        styleName: 'CJK',
      ).emit(context, sink);

      expect(sink.texts, isEmpty);
      expect(sink.polylines, isNotEmpty);
    });
  });

  test('an MTEXT \\f pair keeps its own big font', () {
    final document = drawing(
      textStyles: const [TextStyleDef(name: 'CHINA', fontFamily: 'none.shx')],
    );
    final context = document.emitContext(
      tolerance: 0.1,
      shxFonts: ShxFontTable({'wide': _wideFont(), 'big': _bigFont()}),
    );
    const entity = MTextEntity(
      id: 1,
      position: Vec2.zero(),
      content: '\\fwide,big|b0;中',
      height: 10,
      styleName: 'CHINA',
    );
    final sink = PolylineSink();
    entity.emit(context, sink);

    // The override names `main,big`; a single lookup for that pair used to
    // miss and leave the whole run on the TTF face.
    expect(sink.texts, isEmpty);
    expect(sink.polylines, isNotEmpty);
    expect(
      context.measureFor('CHINA', fontOverride: 'wide,big')('中', 10),
      closeTo(10, 1e-9),
    );
  });

  test('the STYLE face is skipped for a TTF override', () {
    final context = _context(shxFonts: fonts);
    // The WIDE style strokes; an inline `\fArial` run measures on the TTF
    // callback, so wrapping matches what the painter will draw.
    expect(context.measureFor('WIDE')('AA', 10), closeTo(40, 1e-9));
    expect(
      context.measureFor('WIDE', fontOverride: 'Arial')('AA', 10),
      closeTo(20, 1e-9),
    );
    expect(context.measureRuns('WIDE')('AA', 10, 'Arial'), closeTo(20, 1e-9));
    expect(context.measureRuns('WIDE')('AA', 10, ''), closeTo(40, 1e-9));
    expect(context.measureRuns('HALF')('AA', 10, 'Arial'), closeTo(10, 1e-9));
  });

  test('an available big font strokes CJK without its main font', () {
    final document = drawing(
      textStyles: const [
        TextStyleDef(
          name: 'CHINA',
          fontFamily: 'missing.shx',
          bigFontFamily: 'big.shx',
        ),
      ],
    );
    final context = document.emitContext(
      tolerance: 0.1,
      shxFonts: ShxFontTable({'big': _bigFont()}),
      measureWidth: (text, height, _) => text.length * height * 2,
    );

    for (final content in ['A中B', r'\Fmissing,big|c136;A中B']) {
      final sink = PolylineSink();
      MTextEntity(
        id: 1,
        position: Vec2.zero(),
        content: content,
        height: 10,
        styleName: 'CHINA',
      ).emit(context, sink);

      expect(sink.texts.map((text) => text.text), ['A', 'B']);
      expect(sink.texts.last.origin.x, closeTo(30, 1e-9));
      expect(sink.polylines, hasLength(1));
    }
    expect(context.measureFor('CHINA')('A中B', 10), closeTo(50, 1e-9));
    expect(
      context.measureFor('CHINA', fontOverride: 'missing,big')('A中B', 10),
      closeTo(50, 1e-9),
    );
    expect(context.measureFor('CHINA', fontOverride: 'Arial')('中', 10), 20);
  });

  group('CJK through a big font', () {
    test('measurement mixes the Latin and CJK advances', () {
      final stroke = ShxStrokeText(main: _wideFont(), big: _bigFont());
      expect(stroke.canStroke('A中'), isTrue);
      // A: two font units at above=1, so 20 world units at height 10.
      // 中: 48 units at above=48, so 10 world units.
      expect(stroke.measureWidth('A中', height: 10), closeTo(30, 1e-9));
      expect(stroke.layout('A中', origin: Vec2.zero(), height: 10), isNotEmpty);
    });

    test('a missing CJK glyph sends the whole run to TTF', () {
      final stroke = ShxStrokeText(main: _wideFont(), big: _bigFont());
      expect(stroke.canStroke('A開'), isFalse);
    });
  });

  test('a Unicode glyph can come from the main SHX face', () {
    final main = ShxFont(
      header: 'AutoCAD-86 unifont 1.0',
      above: 2,
      glyphs: {
        0x100: const ShxGlyph(
          code: 0x100,
          name: 'Ā',
          commands: [ShxDraw(to: Vec2(3, 2), penDown: true)],
          advance: 3,
        ),
      },
    );
    final stroke = ShxStrokeText(main: main, big: _bigFont());
    expect(stroke.measureWidth('Ā', height: 10), 15);
    expect(
      stroke.layout('Ā', origin: Vec2.zero(), height: 10).single.last,
      const Vec2(15, 10),
    );
  });

  test('MTEXT falls back for CJK with a matching Latin low byte', () {
    final document = drawing(textStyles: const [_wide]);
    final context = document.emitContext(
      tolerance: 0.1,
      shxFonts: ShxFontTable({'wide': _wideFont()}),
    );
    final sink = PolylineSink();
    const MTextEntity(
      id: 1,
      position: Vec2.zero(),
      content: 'A桂桂B',
      height: 10,
      styleName: 'WIDE',
    ).emit(context, sink);

    expect(sink.texts.map((text) => text.text), ['桂桂']);
    expect(sink.texts.single.origin.x, closeTo(20, 1e-9));
    expect(sink.polylines, hasLength(2));
  });

  test('MTEXT strokes CJK when the style names a big font', () {
    final document = drawing(
      textStyles: const [
        TextStyleDef(
          name: 'CHINA',
          fontFamily: 'romans.shx',
          bigFontFamily: 'big.shx',
        ),
      ],
    );
    final context = document.emitContext(
      tolerance: 0.1,
      shxFonts: ShxFontTable({'romans': _wideFont(), 'big': _bigFont()}),
    );
    const entity = MTextEntity(
      id: 1,
      position: Vec2.zero(),
      content: '中',
      height: 10,
      styleName: 'CHINA',
    );
    final sink = PolylineSink();
    entity.emit(context, sink);

    expect(sink.texts, isEmpty, reason: 'the big font is loaded');
    expect(sink.polylines, isNotEmpty);
    expect(context.measureFor('CHINA')('中', 10), greaterThan(0));
  });

  test('a stroked run keeps the STYLE oblique angle', () {
    final stroke = ShxStrokeText(main: _wideFont(), big: null);
    final upright = stroke.layout('A', origin: Vec2.zero(), height: 10);
    final slanted = stroke.layout(
      'A',
      origin: Vec2.zero(),
      height: 10,
      obliqueAngle: 0.3,
    );
    double maxX(List<List<Vec2>> lines) => [
      for (final line in lines)
        for (final point in line) point.x,
    ].reduce((a, b) => a > b ? a : b);
    expect(maxX(slanted), greaterThan(maxX(upright)));
  });

  group('mirrored styles', () {
    const upright = TextStyleDef(name: 'WIDE', fontFamily: 'wide.shx');
    const flipped = TextStyleDef(
      name: 'MIRROR',
      fontFamily: 'wide.shx',
      backwards: true,
      upsideDown: true,
    );
    const position = Vec2(10, 20);

    EmitContext context() =>
        drawing(textStyles: const [upright, flipped]).emitContext(
          tolerance: 0.1,
          shxFonts: ShxFontTable({'wide': _wideFont()}),
        );

    ({double minX, double maxX, double minY, double maxY}) bounds(
      PolylineSink sink,
    ) {
      var minX = double.infinity, maxX = -double.infinity;
      var minY = double.infinity, maxY = -double.infinity;
      for (final xy in sink.polylines) {
        for (var i = 0; i + 1 < xy.length; i += 2) {
          if (xy[i] < minX) minX = xy[i];
          if (xy[i] > maxX) maxX = xy[i];
          if (xy[i + 1] < minY) minY = xy[i + 1];
          if (xy[i + 1] > maxY) maxY = xy[i + 1];
        }
      }
      return (minX: minX, maxX: maxX, minY: minY, maxY: maxY);
    }

    test('a stroked run flips about its insertion point', () {
      final plain = PolylineSink();
      const TextEntity(
        id: 1,
        position: position,
        content: 'A',
        height: 10,
        styleName: 'WIDE',
      ).emit(context(), plain);
      final moved = PolylineSink();
      const TextEntity(
        id: 1,
        position: position,
        content: 'A',
        height: 10,
        styleName: 'MIRROR',
      ).emit(context(), moved);

      final before = bounds(plain);
      final after = bounds(moved);
      expect(before.minX, closeTo(10, 1e-9));
      expect(before.maxX, closeTo(30, 1e-9));
      expect(before.minY, closeTo(20, 1e-9));
      expect(before.maxY, closeTo(30, 1e-9));
      // The same glyph, mirrored through the insertion point.
      expect(after.minX, closeTo(-10, 1e-9));
      expect(after.maxX, closeTo(10, 1e-9));
      expect(after.minY, closeTo(10, 1e-9));
      expect(after.maxY, closeTo(20, 1e-9));
    });

    test('a mirrored run with a missing glyph stays on the TTF path', () {
      final document = drawing(
        textStyles: const [
          TextStyleDef(
            name: 'CHINA',
            fontFamily: 'wide.shx',
            bigFontFamily: 'big.shx',
            backwards: true,
          ),
        ],
      );
      final context = document.emitContext(
        tolerance: 0.1,
        shxFonts: ShxFontTable({'wide': _wideFont(), 'big': _bigFont()}),
        measureWidth: (text, height, _) => text.length * height * 3,
      );
      final sink = PolylineSink();
      const TextEntity(
        id: 1,
        position: Vec2.zero(),
        content: 'A開',
        height: 10,
        styleName: 'CHINA',
      ).emit(context, sink);

      // Strokes and a TTF slice mirror around different pivots, so the rare
      // combination keeps the whole run on the fallback face.
      expect(sink.polylines, isEmpty);
      expect(sink.texts.single.text, 'A開');
      expect(sink.texts.single.backwards, isTrue);
      expect(context.measureRuns('CHINA')('A開', 10, ''), 60);
    });
  });

  test('a stroked run draws its underline rule', () {
    final document = drawing(textStyles: const [_wide]);
    final context = document.emitContext(
      tolerance: 0.1,
      shxFonts: ShxFontTable({'wide': _wideFont()}),
    );
    final plain = PolylineSink();
    const MTextEntity(
      id: 1,
      position: Vec2.zero(),
      content: 'A',
      height: 10,
      styleName: 'WIDE',
    ).emit(context, plain);
    final ruled = PolylineSink();
    const MTextEntity(
      id: 1,
      position: Vec2.zero(),
      content: '\\LA',
      height: 10,
      styleName: 'WIDE',
    ).emit(context, ruled);

    expect(ruled.polylines.length, plain.polylines.length + 1);
  });
}
