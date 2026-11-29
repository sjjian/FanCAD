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

  /// The stroke layout a STYLE resolves to.
  ///
  /// A STYLE may name the CJK face itself instead of listing it as the big
  /// font (`hztxt.shx` with no big-font column is a common DXF). The same face
  /// then answers both ASCII and CJK, instead of sending every Chinese run to
  /// the TTF substitute.
  factory ShxStrokeText.resolve({required ShxFont? main, ShxFont? big}) =>
      ShxStrokeText(
        main: main,
        big: big ?? (main?.isBigFont == true ? main : null),
      );

  final ShxFont? main;
  final ShxFont? big;

  /// True when every character has a stroke source.
  ///
  /// A run with one unmapped character is split by [segments]: the mapped
  /// characters stay strokes and only the unmapped slice uses the TTF face.
  bool canStroke(String text) {
    if (text.isEmpty) return false;
    for (final rune in text.runes) {
      if (glyphFor(rune) == null) return false;
    }
    return true;
  }

  ShxGlyph? glyphFor(int rune) => _resolveGlyph(rune)?.glyph;

  ({ShxFont font, ShxGlyph glyph})? _resolveGlyph(int rune) {
    final main = this.main;
    if (rune <= 0xFF) {
      if (main == null) return null;
      final glyph = main.glyphForRune(rune);
      return glyph == null ? null : (font: main, glyph: glyph);
    }
    final big = this.big;
    final bigGlyph = big?.glyphForRune(rune);
    if (big != null && bigGlyph != null) return (font: big, glyph: bigGlyph);
    if (main == null || main == big) return null;
    final glyph = main.glyphForRune(rune);
    return glyph == null ? null : (font: main, glyph: glyph);
  }

  /// Splits [text] into stroke and fallback slices, in reading order.
  ///
  /// The emitter strokes a slice with the SHX faces and hands the others to
  /// the TTF path, so one unmapped symbol no longer turns a whole Chinese note
  /// into a system font. Adjacent characters with the same answer share a
  /// slice, which keeps the emitted run count low.
  List<({String text, bool stroke})> segments(String text) {
    final out = <({String text, bool stroke})>[];
    if (text.isEmpty) return out;
    final buffer = StringBuffer();
    bool? stroke;
    for (final rune in text.runes) {
      final hasGlyph = glyphFor(rune) != null;
      if (stroke != null && stroke != hasGlyph) {
        out.add((text: buffer.toString(), stroke: stroke));
        buffer.clear();
      }
      stroke = hasGlyph;
      buffer.writeCharCode(rune);
    }
    if (buffer.isNotEmpty) {
      out.add((text: buffer.toString(), stroke: stroke ?? false));
    }
    return out;
  }

  double measureWidth(
    String text, {
    required double height,
    double widthFactor = 1,
  }) {
    if (text.isEmpty || height <= 0) return 0;
    var width = 0.0;
    for (final rune in text.runes) {
      final resolved = _resolveGlyph(rune);
      if (resolved == null) {
        width += height * 0.6 * widthFactor;
        continue;
      }
      width += _advance(resolved.font, resolved.glyph, height, widthFactor);
    }
    return width;
  }

  List<List<Vec2>> layout(
    String text, {
    required Vec2 origin,
    required double height,
    double rotation = 0,
    double widthFactor = 1,
    double obliqueAngle = 0,
  }) {
    final out = <List<Vec2>>[];
    if (height <= 0) return out;
    var cursor = 0.0;
    for (final rune in text.runes) {
      final resolved = _resolveGlyph(rune);
      if (resolved == null) {
        cursor += height * 0.6 * widthFactor;
        continue;
      }
      final (:font, :glyph) = resolved;
      final start = origin + Vec2(cursor, 0).rotated(rotation);
      out.addAll(
        font.layoutGlyph(
          glyph,
          origin: start,
          height: height,
          rotation: rotation,
          widthFactor: widthFactor,
          obliqueAngle: obliqueAngle,
        ),
      );
      cursor += _advance(font, glyph, height, widthFactor);
    }
    return out;
  }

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
