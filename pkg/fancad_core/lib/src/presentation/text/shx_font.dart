import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:chinese_codec/chinese_codec.dart' show big5, gbk;

import '../../geometry/vector.dart';

/// One stroked glyph from an SHX shape font.
class ShxGlyph {
  const ShxGlyph({
    required this.code,
    required this.name,
    required this.commands,
    this.advance,
  });

  final int code;
  final String name;
  final List<ShxDraw> commands;

  /// Pen advance in font units, when the file stated it.
  ///
  /// A glyph parsed from a font ends with a pen-up move to the next origin;
  /// the final X is its advance. Hand-built glyphs leave this null and the
  /// table falls back to the rightmost point.
  final double? advance;
}

/// A pen movement in a glyph.
class ShxDraw {
  const ShxDraw({required this.to, required this.penDown});

  final Vec2 to;
  final bool penDown;
}

/// A parsed AutoCAD SHX shape or unifont.
///
/// SHX is the font format DWG drawings actually reference. Rendering TEXT
/// without it produces a substitute that is the wrong width, which then
/// misplaces every dimension that was laid out against the original font.
///
/// Three layouts exist inside the same container:
///
/// * `AutoCAD-86 unifont`: a header record with the face metrics, then one
///   `(code, length, name, commands)` record per glyph;
/// * `AutoCAD-86 bigfont`: a sparse `code -> (length, offset)` table whose
///   codes are a CJK code page (GBK or Big5);
/// * `AutoCAD-86 shapes`: a `(number, length)` table followed by the payloads.
class ShxFont {
  ShxFont({
    required this.header,
    required this.glyphs,
    this.above = 1,
    this.below = 0,
    this.mode = 0,
    this.fontName = '',
    Map<int, Uint8List>? lazyGlyphs,
    List<Encoding> codePages = const [],
  }) : _lazyGlyphs = lazyGlyphs,
       _codePages = codePages;

  final String header;
  final Map<int, ShxGlyph> glyphs;
  final double above;
  final double below;

  /// Font mode from the header: 2 means the 0x0E conditional applies.
  final int mode;

  /// The face name stored in a big font's code-0 record.
  final String fontName;

  final Map<int, Uint8List>? _lazyGlyphs;
  final List<Encoding> _codePages;
  final Map<int, int?> _runeCodes = {};

  bool get isEmpty => glyphs.isEmpty && (_lazyGlyphs?.isEmpty ?? true);

  /// Glyphs the file holds, including big-font records not decoded yet.
  int get glyphCount => _lazyGlyphs?.length ?? glyphs.length;

  bool get isBigFont => header.toLowerCase().contains('bigfont');

  bool get isShapeFile => header.toLowerCase().contains('shapes');

  ShxGlyph? glyph(int code) {
    final direct = glyphs[code] ?? (isBigFont ? null : glyphs[code & 0xFF]);
    if (direct != null) return direct;
    final pending = _lazyGlyphs;
    if (pending == null) return null;
    final payload = pending[code];
    if (payload == null) return null;
    final decoded = _decodeShape(
      _payloadCommands(payload, bigFont: true),
      mode: mode,
      subshapeBytes: 1,
      bigFont: true,
      resolver: _lazyCommands,
    );
    final parsed = ShxGlyph(
      code: code,
      name: '',
      commands: decoded.commands,
      advance: decoded.advance,
    );
    glyphs[code] = parsed;
    return parsed;
  }

  Uint8List? _lazyCommands(int code) {
    final payload = _lazyGlyphs?[code];
    if (payload == null) return null;
    return _payloadCommands(payload, bigFont: true);
  }

  /// The glyph for a Unicode rune.
  ///
  /// ASCII comes straight from the table. A CJK rune is encoded with the big
  /// font's code page (GBK or Big5) and looked up by its two-byte code.
  ShxGlyph? glyphForRune(int rune) {
    if (rune <= 0xFF) return glyph(rune) ?? glyph(0x3F);
    // A few converted big fonts are keyed by Unicode directly.
    final direct = glyph(rune);
    if (direct != null) return direct;
    if (_codePages.isEmpty) return null;
    if (_runeCodes.containsKey(rune)) {
      final cached = _runeCodes[rune];
      return cached == null ? null : glyph(cached);
    }
    for (final page in _codePages) {
      final code = _encode(page, rune);
      if (code == null) continue;
      final found = glyph(code);
      if (found != null) {
        _runeCodes[rune] = code;
        return found;
      }
    }
    _runeCodes[rune] = null;
    return null;
  }

  static int? _encode(Encoding page, int rune) {
    try {
      final bytes = page.encode(String.fromCharCode(rune));
      if (bytes.length == 2) return (bytes[0] << 8) | bytes[1];
    } catch (_) {
      // The code page has no mapping for this rune.
    }
    return null;
  }

  /// Strokes [text] at [origin], scaled so a capital A is about [height] tall.
  List<List<Vec2>> layout(
    String text, {
    required Vec2 origin,
    required double height,
    double rotation = 0,
    double widthFactor = 1,
  }) {
    final scale = _scaleFor(height);
    final polylines = <List<Vec2>>[];
    var cursor = 0.0;

    for (final unit in text.runes) {
      final glyph = glyphForRune(unit);
      if (glyph == null) {
        cursor += _fallbackAdvance * widthFactor;
        continue;
      }
      final start = origin + Vec2(cursor * scale, 0).rotated(rotation);
      polylines.addAll(
        layoutGlyph(
          glyph,
          origin: start,
          height: height,
          rotation: rotation,
          widthFactor: widthFactor,
        ),
      );
      cursor += advanceOf(glyph) * widthFactor;
    }
    return polylines;
  }

  /// Strokes one glyph. A SHAPE entity uses this directly: its `shapeNumber`
  /// selects a glyph from a shape file, not a character from a text run.
  List<List<Vec2>> layoutGlyph(
    ShxGlyph glyph, {
    required Vec2 origin,
    required double height,
    double rotation = 0,
    double widthFactor = 1,
    double obliqueAngle = 0,
  }) {
    if (height <= 0) return const [];
    final scale = _scaleFor(height);
    final cos = math.cos(rotation);
    final sin = math.sin(rotation);
    final shear = math.tan(obliqueAngle);
    Vec2 world(Vec2 point) {
      final x = point.x * widthFactor + point.y * shear;
      final y = point.y;
      return Vec2(
        origin.x + (x * cos - y * sin) * scale,
        origin.y + (x * sin + y * cos) * scale,
      );
    }

    final polylines = <List<Vec2>>[];
    var current = <Vec2>[];
    var pen = Vec2.zero();
    for (final command in glyph.commands) {
      final from = pen;
      pen = command.to;
      if (command.penDown) {
        if (current.isEmpty) current.add(world(from));
        current.add(world(pen));
      } else if (current.length >= 2) {
        polylines.add(current);
        current = <Vec2>[];
      } else {
        current = <Vec2>[];
      }
    }
    if (current.length >= 2) polylines.add(current);
    return polylines;
  }

  /// Advance width of [text] at [height], using the same cursor rules as
  /// [layout]. Missing glyphs take the 0.6 em fallback so wrapping still
  /// terminates.
  double measureWidth(
    String text, {
    required double height,
    double widthFactor = 1,
  }) {
    if (text.isEmpty || height <= 0) return 0;
    final scale = _scaleFor(height);
    var cursor = 0.0;
    for (final unit in text.runes) {
      final glyph = glyphForRune(unit);
      if (glyph == null) {
        cursor += _fallbackAdvance * widthFactor;
        continue;
      }
      cursor += advanceOf(glyph) * widthFactor;
    }
    return cursor * scale;
  }

  double _scaleFor(double height) =>
      isShapeFile ? height : (above == 0 ? height : height / above);

  double get _fallbackAdvance => above > 0 ? above * 0.6 : 0.6;

  /// Advance of [glyph] in font units, or its rightmost point when unstated.
  double advanceOf(ShxGlyph glyph) {
    final stated = glyph.advance;
    if (stated != null) return stated;
    var maxX = 0.0;
    for (final command in glyph.commands) {
      if (command.to.x > maxX) maxX = command.to.x;
    }
    return maxX == 0 ? above : maxX;
  }

  /// Parses a binary SHX buffer. Unknown or truncated files produce an empty
  /// font rather than throwing: a missing font must not prevent a drawing
  /// from opening.
  static ShxFont parse(Uint8List bytes) {
    if (bytes.length < 24) return ShxFont(header: '', glyphs: const {});
    final headerEnd = bytes.indexOf(0x1A);
    if (headerEnd <= 0 || headerEnd > 512) {
      return ShxFont(header: '', glyphs: const {});
    }
    final header = latin1.decode(bytes.sublist(0, headerEnd)).trim();
    final view = ByteData.sublistView(bytes);
    final start = headerEnd + 1;
    if (start + 4 > bytes.length) {
      return ShxFont(header: header, glyphs: const {});
    }
    final lower = header.toLowerCase();
    if (lower.contains('bigfont')) {
      return _parseBigfont(bytes, view, header, start);
    }
    if (lower.contains('shapes')) {
      return _parseShapes(bytes, view, header, start);
    }
    return _parseUnifont(bytes, view, header, start);
  }

  static ShxFont _parseUnifont(
    Uint8List bytes,
    ByteData view,
    String header,
    int start,
  ) {
    if (start + 6 > bytes.length) {
      return ShxFont(header: header, glyphs: const {});
    }
    final count = view.getUint32(start, Endian.little);
    final recordLength = view.getUint16(start + 4, Endian.little);
    var offset = start + 6;
    final recordStart = offset;
    final nameEnd = bytes.indexOf(0, offset);
    if (nameEnd < 0 || nameEnd + 7 > bytes.length) {
      return ShxFont(header: header, glyphs: const {});
    }
    offset = nameEnd + 1;
    final above = bytes[offset].toDouble();
    final below = bytes[offset + 1].toDouble();
    final mode = bytes[offset + 2];
    offset += 6;
    final statedEnd = recordStart + recordLength;
    if (recordLength > 0 && statedEnd > offset && statedEnd <= bytes.length) {
      offset = statedEnd;
    }
    if (count == 0 || count > 100000) {
      return ShxFont(header: header, glyphs: const {});
    }

    final payloads = <int, Uint8List>{};
    // The header record takes one slot in `count`.
    for (var i = 0; i < count - 1 && offset + 4 <= bytes.length; i++) {
      final code = view.getUint16(offset, Endian.little);
      final length = view.getUint16(offset + 2, Endian.little);
      offset += 4;
      if (length <= 0 || offset + length > bytes.length) break;
      payloads[code] = bytes.sublist(offset, offset + length);
      offset += length;
    }

    Uint8List? resolver(int code) {
      final payload = payloads[code];
      return payload == null ? null : _splitPayload(payload).data;
    }

    final glyphs = <int, ShxGlyph>{};
    payloads.forEach((code, payload) {
      final split = _splitPayload(payload);
      final decoded = _decodeShape(
        split.data,
        mode: mode,
        subshapeBytes: 2,
        bigFont: false,
        resolver: resolver,
      );
      glyphs[code] = ShxGlyph(
        code: code,
        name: split.name,
        commands: decoded.commands,
        advance: decoded.advance,
      );
    });
    return ShxFont(
      header: header,
      glyphs: glyphs,
      above: above,
      below: below,
      mode: mode,
    );
  }

  static ShxFont _parseShapes(
    Uint8List bytes,
    ByteData view,
    String header,
    int start,
  ) {
    if (start + 6 > bytes.length) {
      return ShxFont(header: header, glyphs: const {});
    }
    final count = view.getUint16(start + 4, Endian.little);
    var offset = start + 6;
    if (count == 0 || count > 4096 || offset + count * 4 > bytes.length) {
      return ShxFont(header: header, glyphs: const {});
    }
    final refs = <(int, int)>[];
    for (var i = 0; i < count; i++) {
      refs.add((
        view.getUint16(offset, Endian.little),
        view.getUint16(offset + 2, Endian.little),
      ));
      offset += 4;
    }

    var above = 1.0;
    var below = 0.0;
    var mode = 0;
    final payloads = <int, Uint8List>{};
    for (final (code, length) in refs) {
      if (length <= 0 || offset + length > bytes.length) break;
      final payload = bytes.sublist(offset, offset + length);
      offset += length;
      if (code == 0) {
        final nameEnd = payload.indexOf(0);
        if (nameEnd < 0) continue;
        final metrics = payload.sublist(nameEnd + 1);
        if (metrics.length >= 3) {
          above = metrics[0].toDouble();
          below = metrics[1].toDouble();
          mode = metrics[2];
        }
        continue;
      }
      payloads[code] = payload;
    }

    Uint8List? resolver(int code) {
      final payload = payloads[code];
      return payload == null ? null : _splitPayload(payload).data;
    }

    final glyphs = <int, ShxGlyph>{};
    payloads.forEach((code, payload) {
      final split = _splitPayload(payload);
      final decoded = _decodeShape(
        split.data,
        mode: mode,
        subshapeBytes: 1,
        bigFont: false,
        resolver: resolver,
      );
      glyphs[code] = ShxGlyph(
        code: code,
        name: split.name,
        commands: decoded.commands,
        advance: decoded.advance,
      );
    });
    return ShxFont(
      header: header,
      glyphs: glyphs,
      above: above,
      below: below,
      mode: mode,
    );
  }

  /// Reads a big font: a sparse `code -> (length, offset)` table, then the
  /// payloads. Codes are the font's two-byte code page (GBK or Big5); the
  /// records are decoded on first use so a 600 KB face does not build tens of
  /// thousands of stroke lists while a drawing opens.
  static ShxFont _parseBigfont(
    Uint8List bytes,
    ByteData view,
    String header,
    int start,
  ) {
    if (start + 6 > bytes.length) {
      return ShxFont(header: header, glyphs: const {});
    }
    final count = view.getUint16(start + 2, Endian.little);
    final changeCount = view.getUint16(start + 4, Endian.little);
    var offset = start + 6;
    if (changeCount > 0) {
      if (offset + changeCount * 4 > bytes.length) {
        return ShxFont(header: header, glyphs: const {});
      }
      offset += changeCount * 4;
    }
    if (count == 0 || count > 100000) {
      return ShxFont(header: header, glyphs: const {});
    }
    if (offset + count * 8 > bytes.length) {
      return ShxFont(header: header, glyphs: const {});
    }
    final entries = <int, (int, int)>{};
    for (var i = 0; i < count; i++) {
      final code = view.getUint16(offset, Endian.little);
      final length = view.getUint16(offset + 2, Endian.little);
      final fileOffset = view.getUint32(offset + 4, Endian.little);
      offset += 8;
      if (length == 0 || fileOffset == 0) continue;
      if (fileOffset + length > bytes.length) continue;
      entries[code] = (fileOffset, length);
    }

    var above = 1.0;
    var below = 0.0;
    var mode = 0;
    var fontName = '';
    final headerRecord = entries.remove(0);
    if (headerRecord != null) {
      final payload = bytes.sublist(
        headerRecord.$1,
        headerRecord.$1 + headerRecord.$2,
      );
      final nameEnd = payload.indexOf(0);
      final nameBytes = nameEnd > 0
          ? payload.sublist(0, nameEnd)
          : const <int>[];
      final metrics = payload.sublist(nameEnd < 0 ? 0 : nameEnd + 1);
      if (metrics.length >= 3) {
        above = metrics[0].toDouble();
        below = metrics[1].toDouble();
        mode = metrics[2];
      }
      // Some GBK big fonts put the cap height in `below` and leave `above`
      // at zero; their glyphs still reach that height.
      if (above == 0 && below > 0) above = below;
      fontName = _decodeName(nameBytes);
    }

    final lazy = <int, Uint8List>{};
    entries.forEach((code, span) {
      lazy[code] = bytes.sublist(span.$1, span.$1 + span.$2);
    });
    return ShxFont(
      header: header,
      glyphs: {},
      above: above,
      below: below,
      mode: mode,
      fontName: fontName,
      lazyGlyphs: lazy,
      codePages: _pagesFor(fontName),
    );
  }

  static String _decodeName(List<int> nameBytes) {
    if (nameBytes.isEmpty) return '';
    final ascii = latin1.decode(nameBytes);
    if (nameBytes.every((byte) => byte < 0x80)) return ascii;
    try {
      return gbk.decode(nameBytes);
    } catch (_) {
      return ascii;
    }
  }

  /// The code pages to try for a big font, from its declared name.
  ///
  /// `chineset.shx` is the Traditional (Big5) face; `gbcbig.shx` and
  /// `hztxt.shx` are Simplified (GBK). An unknown name tries both, but a
  /// named face uses only its page so a code cannot hit the wrong glyph.
  static List<Encoding> _pagesFor(String fontName) {
    final lower = fontName.toLowerCase();
    if (lower.contains('big5') ||
        lower.contains('traditional') ||
        lower.contains('chineset')) {
      return const [big5];
    }
    if (lower.contains('gb') ||
        lower.contains('simplified') ||
        lower.contains('hztxt') ||
        lower.contains('汉字') ||
        lower.contains('漢字')) {
      return const [gbk];
    }
    return const [gbk, big5];
  }

  /// Splits a unifont or shape record into its optional name and command bytes.
  static ({String name, Uint8List data}) _splitPayload(Uint8List payload) {
    if (payload.isEmpty) return (name: '', data: payload);
    if (payload[0] == 0) {
      return (name: '', data: payload.sublist(1));
    }
    final end = payload.indexOf(0);
    if (end > 0 && end <= 64) {
      final letters = payload.sublist(0, end);
      if (letters.every((byte) => byte >= 0x20 && byte < 0x7F)) {
        return (name: latin1.decode(letters), data: payload.sublist(end + 1));
      }
    }
    return (name: '', data: payload);
  }

  /// A big-font record carries its two-byte code (sometimes empty) before the
  /// commands, so the first NUL within a few bytes is the separator.
  static Uint8List _payloadCommands(
    Uint8List payload, {
    required bool bigFont,
  }) {
    if (!bigFont) return _splitPayload(payload).data;
    // A big-font record may carry a two-byte code or a full GBK name before
    // the commands; the first NUL always ends that prefix.
    final end = payload.indexOf(0);
    return end >= 0 ? payload.sublist(end + 1) : payload;
  }

  static ({List<ShxDraw> commands, double advance}) _decodeShape(
    Uint8List data, {
    required int mode,
    required int subshapeBytes,
    required bool bigFont,
    Uint8List? Function(int code)? resolver,
  }) {
    final commands = <ShxDraw>[];
    final state = _ShapeState();
    _runShape(
      data,
      commands,
      state,
      mode: mode,
      subshapeBytes: subshapeBytes,
      bigFont: bigFont,
      resolver: resolver,
      depth: 0,
    );
    return (commands: commands, advance: state.x);
  }

  static void _runShape(
    Uint8List data,
    List<ShxDraw> out,
    _ShapeState state, {
    required int mode,
    required int subshapeBytes,
    required bool bigFont,
    Uint8List? Function(int code)? resolver,
    required int depth,
  }) {
    var i = 0;
    while (i < data.length) {
      final op = data[i++];
      if (op == 0) break;
      if (op == 1) {
        if (state.takeSkip()) continue;
        state.penDown = true;
        state.mark(out);
        continue;
      }
      if (op == 2) {
        if (state.takeSkip()) continue;
        state.penDown = false;
        continue;
      }
      if (op == 3 || op == 4) {
        if (i >= data.length) break;
        final factor = data[i++];
        if (state.takeSkip() || factor == 0) continue;
        if (op == 3) {
          state.scale /= factor;
        } else {
          state.scale *= factor;
        }
        continue;
      }
      if (op == 5) {
        if (state.takeSkip()) continue;
        state.stack.add(Vec2(state.x, state.y));
        continue;
      }
      if (op == 6) {
        if (state.takeSkip()) continue;
        if (state.stack.isNotEmpty) {
          final point = state.stack.removeLast();
          state.x = point.x;
          state.y = point.y;
          state.penDown = false;
          state.mark(out);
        }
        continue;
      }
      if (op == 7) {
        var code = 0;
        if (bigFont) {
          if (i >= data.length) break;
          code = data[i++];
          if (code == 0) {
            // A placed extended glyph: two-byte code plus origin and size.
            i += 6;
            state.takeSkip();
            continue;
          }
        } else if (subshapeBytes == 2) {
          if (i + 1 >= data.length) break;
          code = data[i] | (data[i + 1] << 8);
          i += 2;
        } else {
          if (i >= data.length) break;
          code = data[i++];
        }
        if (state.takeSkip()) continue;
        final sub = resolver?.call(code);
        if (sub != null && depth < 8) {
          final savedScale = state.scale;
          _runShape(
            sub,
            out,
            state,
            mode: mode,
            subshapeBytes: subshapeBytes,
            bigFont: bigFont,
            resolver: resolver,
            depth: depth + 1,
          );
          state.scale = savedScale;
        }
        continue;
      }
      if (op == 8) {
        if (i + 1 >= data.length) break;
        final dx = _signed(data[i++]);
        final dy = _signed(data[i++]);
        if (state.takeSkip()) continue;
        state.step(dx, dy, out);
        continue;
      }
      if (op == 9) {
        while (i + 1 < data.length) {
          final dx = _signed(data[i++]);
          final dy = _signed(data[i++]);
          if (dx == 0 && dy == 0) break;
          if (state.takeSkip()) continue;
          state.step(dx, dy, out);
        }
        continue;
      }
      // 0x0E only guards the command that follows it, and only for a dual
      // font drawn horizontally. Everyone else ignores it.
      if (op == 0x0E) {
        state.skip = mode == 2;
        continue;
      }
      if (op >= 0x10) {
        final length = (op >> 4) & 0x0F;
        final direction = op & 0x0F;
        if (length == 0) continue;
        if (state.takeSkip()) continue;
        final unit = _directions[direction];
        state.step(unit.x * length, unit.y * length, out);
        continue;
      }
      if (op == 0x0A) {
        if (i + 1 >= data.length) break;
        final radius = data[i++] * state.scale;
        final spec = data[i++];
        if (state.takeSkip()) continue;
        _octantArc(out, radius, spec, state, state.penDown);
        state.mark(out);
        continue;
      }
      if (op == 0x0B) {
        if (i + 4 >= data.length) break;
        final startOffset = data[i++];
        final endOffset = data[i++];
        final radiusHigh = data[i++];
        final radiusLow = data[i++];
        final spec = data[i++];
        if (state.takeSkip()) continue;
        _fractionalArc(
          out,
          (256 * radiusHigh + radiusLow) * state.scale,
          startOffset,
          endOffset,
          spec,
          state,
          state.penDown,
        );
        state.mark(out);
        continue;
      }
      if (op == 0x0C) {
        if (i + 2 >= data.length) break;
        final dx = _signed(data[i++]);
        final dy = _signed(data[i++]);
        final bulge = _signed(data[i++]);
        if (state.takeSkip()) continue;
        _bulgeArc(
          out,
          dx * state.scale,
          dy * state.scale,
          bulge,
          state,
          state.penDown,
        );
        state.x += dx * state.scale;
        state.y += dy * state.scale;
        state.mark(out);
        continue;
      }
      if (op == 0x0D) {
        while (i + 2 < data.length) {
          final dx = _signed(data[i++]);
          final dy = _signed(data[i++]);
          if (dx == 0 && dy == 0) break;
          final bulge = _signed(data[i++]);
          if (state.takeSkip()) continue;
          _bulgeArc(
            out,
            dx * state.scale,
            dy * state.scale,
            bulge,
            state,
            state.penDown,
          );
          state.x += dx * state.scale;
          state.y += dy * state.scale;
          state.mark(out);
        }
        continue;
      }
    }
  }

  static void _octantArc(
    List<ShxDraw> out,
    double radius,
    int spec,
    _ShapeState state,
    bool penDown,
  ) {
    var start = (spec >> 4) & 0x07;
    var span = spec & 0x07;
    final ccw = (spec >> 7) & 0x01 != 0;
    if (span == 0) span = 8;
    if (ccw) start = -start;
    final startAngle = start * math.pi / 4;
    final endAngle = (span + start) * math.pi / 4;
    _sampleArc(out, radius, startAngle, endAngle, state, penDown);
  }

  static void _fractionalArc(
    List<ShxDraw> out,
    double radius,
    int startOffset,
    int endOffset,
    int spec,
    _ShapeState state,
    bool penDown,
  ) {
    var start = (spec >> 4) & 0x07;
    var span = spec & 0x07;
    final ccw = (spec >> 7) & 0x01 != 0;
    if (span == 0) span = 8;
    if (ccw) start = -start;
    const octant = math.pi / 4;
    final startAngle = start * octant + startOffset * octant / 256;
    final endAngle = (span + start) * octant + endOffset * octant / 256;
    _sampleArc(out, radius, startAngle, endAngle, state, penDown);
  }

  static void _sampleArc(
    List<ShxDraw> out,
    double radius,
    double startAngle,
    double endAngle,
    _ShapeState state,
    bool penDown,
  ) {
    if (radius == 0) return;
    final cx = state.x - radius * math.cos(startAngle);
    final cy = state.y - radius * math.sin(startAngle);
    const segments = 8;
    for (var i = 1; i <= segments; i++) {
      final angle = startAngle + (endAngle - startAngle) * i / segments;
      state.x = cx + radius * math.cos(angle);
      state.y = cy + radius * math.sin(angle);
      out.add(ShxDraw(to: Vec2(state.x, state.y), penDown: penDown));
    }
  }

  static void _bulgeArc(
    List<ShxDraw> out,
    double dx,
    double dy,
    int bulge,
    _ShapeState state,
    bool penDown,
  ) {
    final radius = math.sqrt(dx * dx + dy * dy) / 2;
    final bx = state.x + dx / 2;
    final by = state.y + dy / 2;
    final angle = math.atan2(dy, dx) - math.pi / 2;
    final mx = bx + radius * (bulge / 127.0) * math.cos(angle);
    final my = by + radius * (bulge / 127.0) * math.sin(angle);
    final x0 = state.x;
    final y0 = state.y;
    const segments = 8;
    for (var i = 1; i <= segments; i++) {
      final t = i / segments;
      final px =
          (1 - t) * (1 - t) * x0 + 2 * (1 - t) * t * mx + t * t * (x0 + dx);
      final py =
          (1 - t) * (1 - t) * y0 + 2 * (1 - t) * t * my + t * t * (y0 + dy);
      out.add(ShxDraw(to: Vec2(px, py), penDown: penDown));
    }
  }

  /// The 16 SHX vector directions. A diagonal is `(1, 1)`, not a unit vector:
  /// this is the table AutoCAD uses, and normalizing it would shrink text.
  static const List<Vec2> _directions = [
    Vec2(1, 0),
    Vec2(1, 0.5),
    Vec2(1, 1),
    Vec2(0.5, 1),
    Vec2(0, 1),
    Vec2(-0.5, 1),
    Vec2(-1, 1),
    Vec2(-1, 0.5),
    Vec2(-1, 0),
    Vec2(-1, -0.5),
    Vec2(-1, -1),
    Vec2(-0.5, -1),
    Vec2(0, -1),
    Vec2(0.5, -1),
    Vec2(1, -1),
    Vec2(1, -0.5),
  ];

  static int _signed(int value) => value < 128 ? value : value - 256;
}

class _ShapeState {
  double x = 0;
  double y = 0;
  double scale = 1;
  bool penDown = true;
  bool skip = false;
  final List<Vec2> stack = [];

  bool takeSkip() {
    if (!skip) return false;
    skip = false;
    return true;
  }

  void mark(List<ShxDraw> out) {
    out.add(ShxDraw(to: Vec2(x, y), penDown: penDown));
  }

  void step(num dx, num dy, List<ShxDraw> out) {
    x += dx * scale;
    y += dy * scale;
    mark(out);
  }
}
