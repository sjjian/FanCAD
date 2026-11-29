import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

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
/// * `AutoCAD-86 bigfont`: a lead-byte table; CJK text still uses the system
///   face, so this is read as empty for now;
/// * `AutoCAD-86 shapes`: a `(number, length)` table followed by the payloads;
///   a SHAPE entity strokes one of these.
class ShxFont {
  ShxFont({
    required this.header,
    required this.glyphs,
    this.above = 1,
    this.below = 0,
    this.mode = 0,
  });

  final String header;
  final Map<int, ShxGlyph> glyphs;
  final double above;
  final double below;

  /// Font mode from the header: 2 means the 0x0E conditional applies.
  final int mode;

  bool get isEmpty => glyphs.isEmpty;

  /// A shape file (as opposed to a text unifont). Shape definitions are
  /// already in shape units, so a SHAPE's size scales them directly instead
  /// of dividing by the unifont's capital-height metric.
  bool get isShapeFile => header.toLowerCase().contains('shapes');

  ShxGlyph? glyph(int code) => glyphs[code] ?? glyphs[code & 0xFF];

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
      final glyph = this.glyph(unit) ?? this.glyph(0x3F);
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
      cursor += _advanceOf(glyph) * widthFactor;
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
      final glyph = this.glyph(unit) ?? this.glyph(0x3F);
      if (glyph == null) {
        cursor += _fallbackAdvance * widthFactor;
        continue;
      }
      cursor += _advanceOf(glyph) * widthFactor;
    }
    return cursor * scale;
  }

  double _scaleFor(double height) =>
      isShapeFile ? height : (above == 0 ? height : height / above);

  double get _fallbackAdvance => above > 0 ? above * 0.6 : 0.6;

  double _advanceOf(ShxGlyph glyph) {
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
      // Big fonts are indexed by a lead byte and used for CJK runs. Those
      // runs already fall back to the system face; the scanner still lists
      // the family so the settings page can show it.
      return ShxFont(header: header, glyphs: const {});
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

    final glyphs = <int, ShxGlyph>{};
    // The header record takes one slot in `count`.
    for (var i = 0; i < count - 1 && offset + 4 <= bytes.length; i++) {
      final code = view.getUint16(offset, Endian.little);
      final length = view.getUint16(offset + 2, Endian.little);
      offset += 4;
      if (length <= 0 || offset + length > bytes.length) break;
      final payload = bytes.sublist(offset, offset + length);
      offset += length;
      final split = _splitPayload(payload);
      final decoded = _decodeShape(split.data, mode: mode, subshapeBytes: 2);
      glyphs[code] = ShxGlyph(
        code: code,
        name: split.name,
        commands: decoded.commands,
        advance: decoded.advance,
      );
    }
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
    final glyphs = <int, ShxGlyph>{};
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
      final split = _splitPayload(payload);
      final decoded = _decodeShape(split.data, mode: mode, subshapeBytes: 1);
      glyphs[code] = ShxGlyph(
        code: code,
        name: split.name,
        commands: decoded.commands,
        advance: decoded.advance,
      );
    }
    return ShxFont(
      header: header,
      glyphs: glyphs,
      above: above,
      below: below,
      mode: mode,
    );
  }

  /// Splits a record into its optional name and its command bytes.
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

  /// Parses one glyph's command stream.
  static ({List<ShxDraw> commands, double advance}) _decodeShape(
    Uint8List data, {
    required int mode,
    required int subshapeBytes,
  }) {
    final commands = <ShxDraw>[];
    final stack = <Vec2>[];
    var x = 0.0;
    var y = 0.0;
    var scale = 1.0;
    var penDown = true;
    var skip = false;

    void mark() => commands.add(ShxDraw(to: Vec2(x, y), penDown: penDown));

    void step(num dx, num dy) {
      x += dx * scale;
      y += dy * scale;
      mark();
    }

    bool skipped() {
      if (!skip) return false;
      skip = false;
      return true;
    }

    var i = 0;
    while (i < data.length) {
      final op = data[i++];
      if (op == 0) break;
      if (op == 1) {
        if (skipped()) continue;
        penDown = true;
        mark();
        continue;
      }
      if (op == 2) {
        if (skipped()) continue;
        penDown = false;
        continue;
      }
      if (op == 3 || op == 4) {
        if (i >= data.length) break;
        final factor = data[i++];
        if (skipped() || factor == 0) continue;
        if (op == 3) {
          scale /= factor;
        } else {
          scale *= factor;
        }
        continue;
      }
      if (op == 5) {
        if (skipped()) continue;
        stack.add(Vec2(x, y));
        continue;
      }
      if (op == 6) {
        if (skipped()) continue;
        if (stack.isNotEmpty) {
          final point = stack.removeLast();
          x = point.x;
          y = point.y;
          penDown = false;
          mark();
        }
        continue;
      }
      if (op == 7) {
        i += subshapeBytes;
        skipped();
        continue;
      }
      if (op == 8) {
        if (i + 1 >= data.length) break;
        final dx = _signed(data[i++]);
        final dy = _signed(data[i++]);
        if (skipped()) continue;
        step(dx, dy);
        continue;
      }
      if (op == 9) {
        var walked = false;
        while (i + 1 < data.length) {
          final dx = _signed(data[i++]);
          final dy = _signed(data[i++]);
          if (dx == 0 && dy == 0) break;
          walked = true;
          if (skipped()) continue;
          step(dx, dy);
        }
        if (!walked) skip = false;
        continue;
      }
      // 0x0E only guards the command that follows it, and only for a dual
      // font drawn horizontally. Everyone else ignores it.
      if (op == 0x0E) {
        skip = mode == 2;
        continue;
      }
      if (op >= 0x10) {
        final length = (op >> 4) & 0x0F;
        final direction = op & 0x0F;
        if (length == 0) continue;
        if (skipped()) continue;
        final unit = _directions[direction];
        step(unit.x * length, unit.y * length);
        continue;
      }
      // Arcs: consume their operands even when the conditional skips them.
      if (op == 0x0A) {
        if (i + 1 >= data.length) break;
        final radius = data[i++] * scale;
        final spec = data[i++];
        if (skipped()) continue;
        _octantArc(commands, radius, spec, x, y, (nx, ny) {
          x = nx;
          y = ny;
        }, penDown);
        mark();
        continue;
      }
      if (op == 0x0B) {
        if (i + 4 >= data.length) break;
        final startOffset = data[i++];
        final endOffset = data[i++];
        final radius = (256 * data[i++] + data[i++]) * scale;
        final spec = data[i++];
        if (skipped()) continue;
        _fractionalArc(commands, radius, startOffset, endOffset, spec, x, y, (
          nx,
          ny,
        ) {
          x = nx;
          y = ny;
        }, penDown);
        mark();
        continue;
      }
      if (op == 0x0C) {
        if (i + 2 >= data.length) break;
        final dx = _signed(data[i++]);
        final dy = _signed(data[i++]);
        final bulge = _signed(data[i++]);
        if (skipped()) continue;
        _bulgeArc(commands, dx * scale, dy * scale, bulge, x, y, penDown);
        x += dx * scale;
        y += dy * scale;
        mark();
        continue;
      }
      if (op == 0x0D) {
        while (i + 2 < data.length) {
          final dx = _signed(data[i++]);
          final dy = _signed(data[i++]);
          if (dx == 0 && dy == 0) break;
          final bulge = _signed(data[i++]);
          if (skipped()) continue;
          _bulgeArc(commands, dx * scale, dy * scale, bulge, x, y, penDown);
          x += dx * scale;
          y += dy * scale;
          mark();
        }
        continue;
      }
    }
    return (commands: commands, advance: x);
  }

  static void _octantArc(
    List<ShxDraw> out,
    double radius,
    int spec,
    double x,
    double y,
    void Function(double, double) moveTo,
    bool penDown,
  ) {
    var start = (spec >> 4) & 0x07;
    var span = spec & 0x07;
    final ccw = (spec >> 7) & 0x01 != 0;
    if (span == 0) span = 8;
    if (ccw) start = -start;
    final startAngle = start * math.pi / 4;
    final endAngle = (span + start) * math.pi / 4;
    _sampleArc(out, radius, startAngle, endAngle, x, y, moveTo, penDown);
  }

  static void _fractionalArc(
    List<ShxDraw> out,
    double radius,
    int startOffset,
    int endOffset,
    int spec,
    double x,
    double y,
    void Function(double, double) moveTo,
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
    _sampleArc(out, radius, startAngle, endAngle, x, y, moveTo, penDown);
  }

  static void _sampleArc(
    List<ShxDraw> out,
    double radius,
    double startAngle,
    double endAngle,
    double x,
    double y,
    void Function(double, double) moveTo,
    bool penDown,
  ) {
    if (radius == 0) return;
    final cx = x - radius * math.cos(startAngle);
    final cy = y - radius * math.sin(startAngle);
    const segments = 8;
    for (var i = 1; i <= segments; i++) {
      final angle = startAngle + (endAngle - startAngle) * i / segments;
      final px = cx + radius * math.cos(angle);
      final py = cy + radius * math.sin(angle);
      out.add(ShxDraw(to: Vec2(px, py), penDown: penDown));
      if (i == segments) moveTo(px, py);
    }
  }

  static void _bulgeArc(
    List<ShxDraw> out,
    double dx,
    double dy,
    int bulge,
    double x,
    double y,
    bool penDown,
  ) {
    final radius = math.sqrt(dx * dx + dy * dy) / 2;
    final bx = x + dx / 2;
    final by = y + dy / 2;
    final angle = math.atan2(dy, dx) - math.pi / 2;
    final mx = bx + radius * (bulge / 127.0) * math.cos(angle);
    final my = by + radius * (bulge / 127.0) * math.sin(angle);
    const segments = 8;
    for (var i = 1; i <= segments; i++) {
      final t = i / segments;
      final px =
          (1 - t) * (1 - t) * x + 2 * (1 - t) * t * mx + t * t * (x + dx);
      final py =
          (1 - t) * (1 - t) * y + 2 * (1 - t) * t * my + t * t * (y + dy);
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
