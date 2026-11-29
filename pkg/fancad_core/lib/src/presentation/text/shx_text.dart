import '../../geometry/vector.dart';
import 'shx_font.dart';

/// Lays out a text run with a Latin face and its optional CJK companion.
///
/// A STYLE names one font and an optional big font. The Latin face covers
/// ASCII; a CJK character is encoded with the big font's code page and looked
/// up by its two-byte code. Both faces share the requested cap height, but
/// each has its own `above` metric, so an advance is converted to world units
/// before it is added to the cursor.
class ShxStrokeText {
  const ShxStrokeText({required this.main, this.big});

  final ShxFont main;
  final ShxFont? big;

  /// True when every character has a stroke source.
  ///
  /// A run with one unmapped character stays on the TTF path as a whole, so a
  /// missing face can never paint a half-empty line.
  bool canStroke(String text) {
    if (text.isEmpty) return false;
    for (final rune in text.runes) {
      if (glyphFor(rune) == null) return false;
    }
    return true;
  }

  ShxGlyph? glyphFor(int rune) {
    if (rune <= 0xFF) return main.glyph(rune) ?? main.glyph(0x3F);
    final big = this.big;
    if (big == null) return null;
    return big.glyphForRune(rune);
  }

  double measureWidth(
    String text, {
    required double height,
    double widthFactor = 1,
  }) {
    if (text.isEmpty || height <= 0) return 0;
    var width = 0.0;
    for (final rune in text.runes) {
      final glyph = glyphFor(rune);
      if (glyph == null) {
        width += height * 0.6 * widthFactor;
        continue;
      }
      width += _advance(_fontFor(rune), glyph, height, widthFactor);
    }
    return width;
  }

  List<List<Vec2>> layout(
    String text, {
    required Vec2 origin,
    required double height,
    double rotation = 0,
    double widthFactor = 1,
  }) {
    final out = <List<Vec2>>[];
    if (height <= 0) return out;
    var cursor = 0.0;
    for (final rune in text.runes) {
      final glyph = glyphFor(rune);
      if (glyph == null) {
        cursor += height * 0.6 * widthFactor;
        continue;
      }
      final font = _fontFor(rune);
      final start = origin + Vec2(cursor, 0).rotated(rotation);
      out.addAll(
        font.layoutGlyph(
          glyph,
          origin: start,
          height: height,
          rotation: rotation,
          widthFactor: widthFactor,
        ),
      );
      cursor += _advance(font, glyph, height, widthFactor);
    }
    return out;
  }

  ShxFont _fontFor(int rune) => rune <= 0xFF ? main : big!;

  static double _advance(
    ShxFont font,
    ShxGlyph glyph,
    double height,
    double widthFactor,
  ) {
    final scale = font.isShapeFile
        ? height
        : (font.above == 0 ? height : height / font.above);
    return font.advanceOf(glyph) * scale * widthFactor;
  }
}
