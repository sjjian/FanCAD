import 'package:fancad_core/src/core.dart';
import 'package:test/test.dart';

ShxFont _font(int code, {double width = 1}) => ShxFont(
  header: 'AutoCAD-86 unifont 1.0',
  above: 1,
  glyphs: {
    code: ShxGlyph(
      code: code,
      name: 'A',
      commands: [
        ShxDraw(to: const Vec2(0, 0), penDown: true),
        ShxDraw(to: Vec2(width, 1), penDown: true),
      ],
    ),
  },
);

void main() {
  group('ShxFontTable.lazy', () {
    test('parses a face on the first lookup and reuses it', () {
      var parses = 0;
      final table = ShxFontTable.lazy({
        'txt': () {
          parses += 1;
          return _font(65);
        },
      });

      expect(table.isEmpty, isFalse);
      expect(table.lookup('TXT.SHX')?.glyph(65), isNotNull);
      expect(table.lookup('txt'), isNotNull);
      expect(parses, 1);
    });

    test('a broken loader is remembered as missing', () {
      var calls = 0;
      final table = ShxFontTable.lazy({
        'broken': () {
          calls += 1;
          throw StateError('truncated');
        },
      });

      expect(table.lookup('broken'), isNull);
      expect(table.lookup('broken'), isNull);
      expect(calls, 1, reason: 'a failing file must not be read every frame');
    });

    test('an empty face is not a usable font', () {
      final table = ShxFontTable.lazy({
        'empty': () => ShxFont(header: 'empty', glyphs: const {}),
      });

      expect(table.isEmpty, isFalse);
      expect(table.lookup('empty'), isNull);
    });

    test('preload parses only the listed faces', () {
      final parsed = <String>[];
      final table = ShxFontTable.lazy({
        'a': () {
          parsed.add('a');
          return _font(65);
        },
        'b': () {
          parsed.add('b');
          return _font(66);
        },
      });

      table.preload(['a']);
      expect(parsed, ['a']);
      table.lookup('b');
      expect(parsed, ['a', 'b']);
    });

    test('an unlisted family stays missing', () {
      final table = ShxFontTable.lazy({'txt': () => _font(65)});
      expect(table.lookup('isocp.shx'), isNull);
    });
  });

  test('an eager table still answers normalized names', () {
    final table = ShxFontTable({'txt': _font(65)});
    expect(table.lookup('TXT.SHX')?.glyph(65), isNotNull);
    expect(table.isEmpty, isFalse);
  });
}
