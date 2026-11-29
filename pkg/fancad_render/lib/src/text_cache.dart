import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'batch.dart';
import 'drawing_font.dart';

/// Caches laid-out paragraphs.
///
/// Text layout is the most expensive per-item work in a CAD frame: shaping a
/// string costs orders of magnitude more than drawing a line. Drawings repeat
/// the same strings constantly — part numbers, dimension values, the same note
/// on twenty sheets — so a keyed cache turns most of that cost into a lookup.
///
/// Colour is part of the key. It could instead be applied at paint time with a
/// colour filter, but that costs a `saveLayer` per text run, and a drawing only
/// uses a handful of distinct colours, so keying on it is the cheaper trade.
class ParagraphCache {
  ParagraphCache({this.capacity = 8192, this.maxCharacters = 1 << 18});

  /// Maximum retained paragraphs. A sheet set shows several thousand labels at
  /// once, and a cap below that evicted every label before the next build could
  /// reuse it.
  final int capacity;

  /// Maximum total characters retained, which bounds what a drawing full of
  /// unique strings — a coordinate table, a sheet of notes — costs in memory.
  /// A paragraph is mostly its native layout object and its text, so counting
  /// the input is a close enough stand-in at about 1 KB per 100 characters.
  final int maxCharacters;

  final LinkedHashMap<_Key, ui.Paragraph> _entries = LinkedHashMap();
  int _characters = 0;
  int _hits = 0;
  int _misses = 0;

  /// MTEXT wrapping measures at model height, which never matches a painted
  /// label. Kept apart so measuring cannot evict what the painter needs.
  late final ParagraphCache _measures = ParagraphCache(capacity: 2048);

  /// Height bands per doubling of size for [obtainBanded].
  static const int bandsPerOctave = 2;

  /// The height [obtainBanded] lays [pixels] out at.
  ///
  /// Neighbouring bands are a factor of 2^(1/[bandsPerOctave]) apart, so the
  /// painter's correcting scale stays within about 19% of one.
  static double heightBand(double pixels) {
    if (!pixels.isFinite || pixels <= 0) return quantiseHeight(pixels);
    final step = (math.log(pixels) * _log2 * bandsPerOctave).round();
    final index = step + _bandBias;
    if (index >= 0 && index < _bands.length) return _bands[index];
    return math.pow(2, step / bandsPerOctave).toDouble();
  }

  static const double _log2 = 1 / math.ln2;

  /// Band `step` is `_bands[step + _bandBias]`.
  static const int _bandBias = 128;

  /// `2^(step / bandsPerOctave)` for step -128..128 — every size from a
  /// hundredth of a pixel to 10^19 of them. A `pow` per label per frame was
  /// measurable on a sheet full of notes, and this table has every answer a
  /// drawing can ask for.
  static final List<double> _bands = List<double>.generate(
    2 * _bandBias + 1,
    (i) => math.pow(2, (i - _bandBias) / bandsPerOctave).toDouble(),
    growable: false,
  );

  int get length => _entries.length;
  int get hits => _hits;
  int get misses => _misses;

  /// Height quantisation, in pixels. Laying out the same label at 12.0 and
  /// 12.02 pixels is wasted work, and the difference is invisible.
  static double quantiseHeight(double pixels) =>
      (pixels * 4).roundToDouble() / 4;

  /// Cap-height of [family] as a fraction of em size. DWG height is cap
  /// height; a font size is the em, so this is how a 5 mm TEXT becomes 5 mm
  /// on paper instead of the 0.72 guess that only fitted one face.
  double capRatio(String family) => const DrawingFontMap().capRatioOf(family);

  ui.Paragraph obtain(TextItem item, {required String fontFamily}) => _obtain(
    item,
    fontFamily: fontFamily,
    height: quantiseHeight(item.pixelHeight),
    wrap: item.wrapWidth <= 0
        ? double.infinity
        : quantiseHeight(item.wrapWidth),
  );

  /// A paragraph laid out at [heightBand], and the scale that brings it to
  /// [TextItem.pixelHeight].
  ///
  /// Every zoom changes every label's pixel height, so a cache keyed on the
  /// exact height re-shapes every visible string on every settled zoom. Glyph
  /// advances scale linearly with size, so shaping once per band and scaling
  /// the result lands within a fraction of a pixel of an exact layout. A wrap
  /// is laid out at the same ratio so the scaled box still matches the MTEXT
  /// width.
  ({ui.Paragraph paragraph, double scale}) obtainBanded(
    TextItem item, {
    required String fontFamily,
  }) {
    final band = heightBand(item.pixelHeight);
    final scale = band > 0 && item.pixelHeight.isFinite
        ? item.pixelHeight / band
        : 1.0;
    if (!scale.isFinite || scale <= 0) {
      return (paragraph: obtain(item, fontFamily: fontFamily), scale: 1.0);
    }
    final paragraph = _obtain(
      item,
      fontFamily: fontFamily,
      height: band,
      wrap: item.wrapWidth <= 0
          ? double.infinity
          : quantiseHeight(item.wrapWidth / scale),
    );
    return (paragraph: paragraph, scale: scale);
  }

  ui.Paragraph _obtain(
    TextItem item, {
    required String fontFamily,
    required double height,
    required double wrap,
  }) {
    final family = item.fontFamily.isEmpty ? fontFamily : item.fontFamily;
    final key = _Key(
      item.text,
      height,
      wrap,
      item.hAlign,
      item.isMultiline,
      item.color,
      family,
      item.tracking,
    );

    final existing = _entries.remove(key);
    if (existing != null) {
      _entries[key] = existing;
      _hits++;
      return existing;
    }
    _misses++;

    final paragraph = _layout(
      item,
      height: height,
      wrap: wrap,
      fontFamily: family,
    );
    _entries[key] = paragraph;
    _characters += item.text.length;
    while (_entries.length > capacity || _characters > maxCharacters) {
      if (_entries.isEmpty) break;
      final oldest = _entries.keys.first;
      _characters -= oldest.text.length;
      _entries.remove(oldest);
    }
    return paragraph;
  }

  /// Advance width of [text] at a model [height], for MTEXT wrapping.
  double measureWidth(
    String text, {
    required double height,
    required String fontFamily,
    double widthFactor = 1,
    double tracking = 1,
  }) {
    if (text.isEmpty || height <= 0) return 0;
    final item = TextItem(
      text: text,
      origin: ui.Offset.zero,
      pixelHeight: height,
      rotation: 0,
      color: const ui.Color(0xFFFFFFFF),
      hAlign: 0,
      vAlign: 0,
      widthFactor: widthFactor,
      tracking: tracking,
      fontFamily: fontFamily,
    );
    final paragraph = _measures.obtain(item, fontFamily: fontFamily);
    return paragraph.maxIntrinsicWidth * widthFactor;
  }

  ui.Paragraph _layout(
    TextItem item, {
    required double height,
    required double wrap,
    required String fontFamily,
  }) {
    final fontSize = height / capRatio(fontFamily);
    final letterSpacing = item.tracking == 1
        ? 0.0
        : (item.tracking - 1) * fontSize;
    final builder =
        ui.ParagraphBuilder(
            ui.ParagraphStyle(
              fontFamily: fontFamily,
              fontSize: fontSize,
              textAlign: switch (item.hAlign) {
                1 => ui.TextAlign.center,
                2 => ui.TextAlign.right,
                _ => ui.TextAlign.left,
              },
              maxLines: item.isMultiline ? null : 1,
              textDirection: ui.TextDirection.ltr,
            ),
          )
          ..pushStyle(
            ui.TextStyle(
              color: item.color,
              fontFamily: fontFamily,
              fontFamilyFallback: [const DrawingFontMap().cjkFamily],
              fontSize: fontSize,
              letterSpacing: letterSpacing,
            ),
          )
          ..addText(item.text);
    final paragraph = builder.build()
      ..layout(
        // An unwrapped run still needs a finite constraint; a width far wider
        // than any plausible line is the conventional stand-in for infinity.
        ui.ParagraphConstraints(width: wrap.isFinite ? wrap : 1e6),
      );
    // paragraph.width is the constraint, not the ink. Leaving it at 1e6 makes
    // a 90° dimension label a kilometre tall; PictureRecorder's viewport cull
    // then drops the draw and the red ticks stay while AL / AW vanish.
    if (!wrap.isFinite) {
      final tight = paragraph.maxIntrinsicWidth;
      if (tight.isFinite && tight > 0) {
        paragraph.layout(ui.ParagraphConstraints(width: tight + 0.5));
      }
    }
    return paragraph;
  }

  void clear() {
    _entries.clear();
    _characters = 0;
    _measures._entries.clear();
    _measures._characters = 0;
  }
}

/// Advance width of a run at [height], used to wrap a MTEXT column.
typedef TextMeasure =
    double Function(String text, double height, String fontFamily);

/// The advance-width callback every text-flattening path measures a column
/// with.
///
/// MTEXT wraps to its box using these widths. The retained list, the scene
/// builder and hit testing each flatten the same entity, so if one of them
/// measures and another falls back to the rough per-character estimate in
/// `MTextLayout`, the same note breaks its lines differently depending on who
/// is drawing it — on screen and in an exported picture alike. The face is
/// resolved exactly the way the scene painter resolves a run that carries no
/// font override.
TextMeasure textMeasureOf(ParagraphCache paragraphs, DrawingFontMap fonts) {
  return (text, height, family) => paragraphs.measureWidth(
    text,
    height: height,
    fontFamily: fonts.resolve(styleFont: family, text: text),
  );
}

class _Key {
  const _Key(
    this.text,
    this.height,
    this.wrapWidth,
    this.hAlign,
    this.isMultiline,
    this.color,
    this.fontFamily,
    this.tracking,
  );

  final String text;
  final double height;
  final double wrapWidth;
  final int hAlign;
  final bool isMultiline;
  final ui.Color color;
  final String fontFamily;
  final double tracking;

  @override
  bool operator ==(Object other) =>
      other is _Key &&
      other.text == text &&
      other.height == height &&
      other.wrapWidth == wrapWidth &&
      other.hAlign == hAlign &&
      other.isMultiline == isMultiline &&
      other.color == color &&
      other.fontFamily == fontFamily &&
      other.tracking == tracking;

  @override
  int get hashCode => Object.hash(
    text,
    height,
    wrapWidth,
    hAlign,
    isMultiline,
    color,
    fontFamily,
    tracking,
  );
}
