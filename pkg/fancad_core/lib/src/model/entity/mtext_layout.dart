import 'dart:math' as math;

import 'package:chinese_codec/chinese_codec.dart' show big5, gbk;

import '../../geometry/vector.dart';
import 'entity.dart';
import 'text_alignment.dart';

/// One laid-out run of MTEXT.
class MTextRun {
  const MTextRun({
    required this.text,
    required this.origin,
    required this.height,
    this.bold = false,
    this.italic = false,
    this.font = '',
    this.color,
    this.widthFactor = 1,
    this.obliqueAngle = 0,
    this.tracking = 1,
    this.underline = false,
    this.overline = false,
    this.strike = false,
    this.hAlign,
    this.barFrom,
    this.barTo,
  });

  final String text;
  final Vec2 origin;
  final double height;
  final bool bold;
  final bool italic;
  final String font;
  final int? color;
  final double widthFactor;
  final double obliqueAngle;
  final double tracking;
  final bool underline;
  final bool overline;
  final bool strike;

  /// Paragraph `\pxq` override; null keeps the entity attachment.
  final TextHAlign? hAlign;

  /// Optional fraction bar or slash, already in model space.
  final Vec2? barFrom;
  final Vec2? barTo;

  MTextRun translated(Vec2 delta) => MTextRun(
    text: text,
    origin: origin + delta,
    height: height,
    bold: bold,
    italic: italic,
    font: font,
    color: color,
    widthFactor: widthFactor,
    obliqueAngle: obliqueAngle,
    tracking: tracking,
    underline: underline,
    overline: overline,
    strike: strike,
    hAlign: hAlign,
    barFrom: barFrom == null ? null : barFrom! + delta,
    barTo: barTo == null ? null : barTo! + delta,
  );
}

/// Parses AutoCAD MTEXT formatting and wraps it into lines.
///
/// The codes (`\P`, `\f…;`, `\C…;`, `{…}`) are the actual payload of almost
/// every note on a professional drawing. Stripping them to a single string
/// loses line breaks and stacking, which is why this exists as a real
/// layout step rather than as a regex.
class MTextLayout {
  const MTextLayout({
    this.measureWidth,
    this.measureWithFont,
    this.hugToAttachment = false,
  });

  /// Optional measured width of a run. When null, wrapping uses 0.6 em per
  /// character — close enough for a missing font, wrong for a real SHX.
  final double Function(String text, double height)? measureWidth;

  /// Measured width of a run when the `\f` family of each fragment matters.
  ///
  /// An MTEXT run can override the STYLE face, and the override decides whether
  /// the renderer strokes or falls back to TTF. Wrapping with the STYLE face
  /// would break the line at a different place than the painter.
  final double Function(String text, double height, String font)?
  measureWithFont;

  /// MULTILEADER stores the landing as the attachment corner. Hugging MTEXT
  /// (width 0) otherwise keeps the insertion on the left of the column so
  /// title-block notes do not walk off the sheet.
  final bool hugToAttachment;

  List<MTextRun> layout(MTextEntity entity) {
    final paragraphs = _parse(entity.content);
    final width = entity.rectangleWidth;
    final runs = <MTextRun>[];
    var y = 0.0;

    for (final paragraph in paragraphs) {
      if (paragraph.isEmpty) {
        y += entity.height * 1.666;
        continue;
      }
      final lines = width <= 0
          ? [paragraph]
          : _wrap(paragraph, width, entity.height);
      var firstLine = true;
      for (final line in lines) {
        if (line.isEmpty) {
          y += entity.height * 1.666;
          firstLine = false;
          continue;
        }
        final style = line.first.style;
        final indent = style.leftIndent + (firstLine ? style.firstIndent : 0);
        firstLine = false;
        final placed = _placeLine(
          entity,
          line,
          Vec2(entity.position.x + indent, entity.position.y - y),
        );
        runs.addAll(placed.runs);
        y += placed.lineHeight;
      }
    }
    if (runs.isEmpty) {
      return [
        MTextRun(text: '', origin: entity.position, height: entity.height),
      ];
    }
    return _attach(entity, runs, y);
  }

  /// Moves the laid-out column so [entity.position] is the attachment corner.
  ///
  /// Attachment is a box corner, not a per-line justify. Right-aligning each
  /// `\P` row independently walked shorter lines toward the insertion and
  /// stacked their tails on top of each other. A hugging column (width 0)
  /// stays left-aligned inside the column; only a defined rectangle justifies
  /// to the attachment.
  ///
  /// Hugging also skips a left/right box shift. Shifting by a guessed glyph
  /// width walked title notes off the sheet; without a drawn rectangle the
  /// insertion stays the left of the column. Center still uses the measured
  /// width so a one-line label stays on its point.
  List<MTextRun> _attach(
    MTextEntity entity,
    List<MTextRun> runs,
    double totalHeight,
  ) {
    var maxRight = entity.position.x;
    for (final run in runs) {
      final right = run.origin.x + _runWidth(run);
      if (right > maxRight) maxRight = right;
    }
    final defined = entity.rectangleWidth > 0;
    final pin = defined || hugToAttachment;
    final columnWidth = defined
        ? entity.rectangleWidth
        : math.max(0.0, maxRight - entity.position.x);

    final justified = [
      for (final run in runs)
        run.translated(Vec2(_inlineDx(entity, run, columnWidth, pin), 0)),
    ];

    final dx = switch (entity.hAlign) {
      TextHAlign.center ||
      TextHAlign.middle ||
      TextHAlign.fit => -columnWidth / 2,
      TextHAlign.right => pin ? -columnWidth : 0.0,
      _ => 0.0,
    };
    final dy = switch (entity.vAlign) {
      TextVAlign.middle => totalHeight / 2,
      TextVAlign.bottom || TextVAlign.baseline => totalHeight,
      _ => 0.0,
    };
    if (dx == 0 && dy == 0) return justified;
    final delta = Vec2(dx, dy);
    return [for (final run in justified) run.translated(delta)];
  }

  double _inlineDx(
    MTextEntity entity,
    MTextRun run,
    double columnWidth,
    bool defined,
  ) {
    final align = run.hAlign ?? (defined ? entity.hAlign : TextHAlign.left);
    final width = _runWidth(run);
    final left = entity.position.x;
    return switch (align) {
      TextHAlign.center ||
      TextHAlign.middle ||
      TextHAlign.fit => left + (columnWidth - width) / 2 - run.origin.x,
      TextHAlign.right => left + columnWidth - width - run.origin.x,
      _ => 0.0,
    };
  }

  double _runWidth(MTextRun run) {
    if (run.text.isEmpty) {
      final from = run.barFrom;
      final to = run.barTo;
      if (from == null || to == null) return 0;
      return (to.x - from.x).abs();
    }
    return _textWidth(run.text, run.height, run.font) * run.widthFactor;
  }

  List<List<_Frag>> _wrap(
    List<_Frag> paragraph,
    double width,
    double entityHeight,
  ) {
    final lines = <List<_Frag>>[];
    var line = <_Frag>[];
    var lineWidth = 0.0;

    void breakLine() {
      if (line.isNotEmpty) lines.add(line);
      line = [];
      lineWidth = 0.0;
    }

    void append(_Frag frag, String text, double w) {
      if (text.isEmpty) return;
      if (line.isNotEmpty && line.last.style == frag.style) {
        line[line.length - 1] = line.last.withText('${line.last.text}$text');
      } else {
        line.add(frag.withText(text));
      }
      lineWidth += w;
    }

    for (final frag in paragraph) {
      if (frag.stack != null) {
        final w = _stackWidth(frag, entityHeight);
        if (line.isNotEmpty && lineWidth + w > width) breakLine();
        line.add(frag);
        lineWidth += w;
        continue;
      }
      final height = _heightOf(frag.style, entityHeight);
      for (var atom in _breakOpportunities(frag.text)) {
        if (atom.isEmpty) continue;
        var w = _atomWidth(atom, frag.style, height);
        if (line.isNotEmpty && lineWidth + w > width) {
          breakLine();
          atom = atom.replaceFirst(RegExp(r'^\s+'), '');
          if (atom.isEmpty) continue;
          w = _atomWidth(atom, frag.style, height);
        }
        if (line.isEmpty && w > width) {
          // AutoCAD breaks an unbroken word that is wider than the column;
          // otherwise a note without spaces would run off the drawing.
          for (final piece in _splitToWidth(atom, frag.style, height, width)) {
            if (line.isNotEmpty) breakLine();
            append(frag, piece, _atomWidth(piece, frag.style, height));
          }
          continue;
        }
        append(frag, atom, w);
      }
    }
    if (line.isNotEmpty) lines.add(line);
    return lines.isEmpty ? [paragraph] : lines;
  }

  /// Splits [text] into the smallest units a line may break between.
  ///
  /// Latin words stay together, while every CJK glyph is its own unit: a
  /// Chinese note usually has no spaces at all, so word-only wrapping never
  /// fires and the whole paragraph overflows its column.
  List<String> _breakOpportunities(String text) {
    final atoms = <String>[];
    final word = StringBuffer();

    void flush() {
      if (word.isNotEmpty) atoms.add(word.toString());
      word.clear();
    }

    for (final rune in text.runes) {
      if (rune == 0x20 || rune == 0x09 || rune == 0x0A || rune == 0x0D) {
        if (word.isNotEmpty && word.toString().trim().isNotEmpty) {
          // The space belongs to the following atom, so a wrapped line never
          // starts with a separator that used to end the previous one.
          atoms.add(word.toString());
          word.clear();
        }
        word.writeCharCode(rune);
        continue;
      }
      if (_isCjkRune(rune)) {
        // A space before a CJK glyph travels with the glyph, the same way a
        // space already travels with the following Latin word.
        final pending = word.toString();
        word.clear();
        final trailing = RegExp(r'\s+$').firstMatch(pending)?.group(0) ?? '';
        final head = pending.substring(0, pending.length - trailing.length);
        if (head.isNotEmpty) atoms.add(head);
        atoms.add('$trailing${String.fromCharCode(rune)}');
        continue;
      }
      word.writeCharCode(rune);
    }
    flush();
    return atoms;
  }

  /// Greedy character split for an atom that cannot fit on a line by itself.
  List<String> _splitToWidth(
    String atom,
    _Style style,
    double height,
    double width,
  ) {
    final pieces = <String>[];
    final buffer = StringBuffer();
    for (final rune in atom.runes) {
      final char = String.fromCharCode(rune);
      final candidate = '$buffer$char';
      if (buffer.isNotEmpty && _atomWidth(candidate, style, height) > width) {
        pieces.add(buffer.toString());
        buffer.clear();
      }
      buffer.write(char);
    }
    if (buffer.isNotEmpty) pieces.add(buffer.toString());
    return pieces;
  }

  double _atomWidth(String text, _Style style, double height) =>
      _textWidth(text, height, style.font) * style.widthFactor;

  ({List<MTextRun> runs, double lineHeight}) _placeLine(
    MTextEntity entity,
    List<_Frag> line,
    Vec2 origin,
  ) {
    final heights = <double>[];
    for (final frag in line) {
      heights.add(
        frag.stack == null
            ? _heightOf(frag.style, entity.height)
            : _heightOf(frag.style, entity.height) * 2.2,
      );
    }
    final lineH = heights.reduce(math.max);
    final runs = <MTextRun>[];
    var x = origin.x;
    for (var i = 0; i < line.length; i++) {
      final frag = line[i];
      final h = _heightOf(frag.style, entity.height);
      final boxH = heights[i];
      final top = switch (frag.style.align) {
        2 => origin.y,
        1 => origin.y - (lineH - boxH) / 2,
        _ => origin.y - (lineH - boxH),
      };
      if (frag.stack != null) {
        final stack = frag.stack!;
        final partH = h * 0.7;
        final upperW = _textWidth(stack.upper, partH, frag.style.font);
        final lowerW = _textWidth(stack.lower, partH, frag.style.font);
        final stackW = math.max(upperW, lowerW);
        final midY = top - partH * 1.05;
        runs.add(
          _run(
            frag.style,
            stack.upper,
            Vec2(x + (stackW - upperW) / 2, top),
            partH,
          ),
        );
        runs.add(
          _run(
            frag.style,
            stack.lower,
            Vec2(x + (stackW - lowerW) / 2, top - partH * 1.15),
            partH,
            barFrom: stack.kind == _StackKind.none ? null : Vec2(x, midY),
            barTo: stack.kind == _StackKind.none
                ? null
                : stack.kind == _StackKind.slash
                ? Vec2(x + stackW, midY - partH * 0.2)
                : Vec2(x + stackW, midY),
          ),
        );
        x += stackW;
        continue;
      }
      if (frag.text.isEmpty) continue;
      runs.add(_run(frag.style, frag.text, Vec2(x, top), h));
      x += _textWidth(frag.text, h, frag.style.font) * frag.style.widthFactor;
    }
    // AutoCAD's default MTEXT line space is 5/3 of the cap height. 1.2 was
    // shorter than the TTF line box, so `\P` rows sat on top of each other.
    return (runs: runs, lineHeight: math.max(lineH, entity.height) * (5 / 3));
  }

  MTextRun _run(
    _Style style,
    String text,
    Vec2 origin,
    double height, {
    Vec2? barFrom,
    Vec2? barTo,
  }) => MTextRun(
    text: text,
    origin: origin,
    height: height,
    bold: style.bold,
    italic: style.italic,
    font: style.font,
    color: style.color,
    widthFactor: style.widthFactor,
    obliqueAngle: style.obliqueAngle,
    tracking: style.tracking,
    underline: style.underline,
    overline: style.overline,
    strike: style.strike,
    hAlign: style.hAlign,
    barFrom: barFrom,
    barTo: barTo,
  );

  double _heightOf(_Style style, double entityHeight) {
    if (style.heightScale != null) return entityHeight * style.heightScale!;
    return style.height ?? entityHeight;
  }

  double _textWidth(String text, double height, [String font = '']) {
    if (text.isEmpty || height <= 0) return 0;
    final withFont = measureWithFont;
    if (withFont != null) return withFont(text, height, font);
    final plain = measureWidth;
    return plain != null ? plain(text, height) : text.length * height * 0.6;
  }

  double _stackWidth(_Frag frag, double entityHeight) {
    final h = _heightOf(frag.style, entityHeight) * 0.7;
    final stack = frag.stack!;
    return math.max(
      _textWidth(stack.upper, h, frag.style.font),
      _textWidth(stack.lower, h, frag.style.font),
    );
  }

  List<List<_Frag>> _parse(String raw) {
    final paragraphs = <List<_Frag>>[<_Frag>[]];
    var style = _Style();
    final saved = <_Style>[];
    final buffer = StringBuffer();

    void flush() {
      if (buffer.isEmpty) return;
      paragraphs.last.add(_Frag(text: buffer.toString(), style: style.copy()));
      buffer.clear();
    }

    var i = 0;
    while (i < raw.length) {
      final char = raw[i];
      if (char == '\\' && i + 1 < raw.length) {
        final code = raw[i + 1];
        switch (code) {
          case 'P':
            flush();
            paragraphs.add([]);
            i += 2;
            continue;
          case '~':
            buffer.write(' ');
            i += 2;
            continue;
          case '\\':
          case '{':
          case '}':
            buffer.write(code);
            i += 2;
            continue;
          case 'L':
            flush();
            style = style.copy(underline: true);
            i += 2;
            continue;
          case 'l':
            flush();
            style = style.copy(underline: false);
            i += 2;
            continue;
          case 'O':
            flush();
            style = style.copy(overline: true);
            i += 2;
            continue;
          case 'o':
            flush();
            style = style.copy(overline: false);
            i += 2;
            continue;
          case 'K':
            flush();
            style = style.copy(strike: true);
            i += 2;
            continue;
          case 'k':
            flush();
            style = style.copy(strike: false);
            i += 2;
            continue;
          case 'U':
            if (i + 6 < raw.length && raw[i + 2] == '+') {
              final value = int.tryParse(
                raw.substring(i + 3, i + 7),
                radix: 16,
              );
              if (value != null) {
                buffer.writeCharCode(value);
                i += 7;
                continue;
              }
            }
            break;
          case 'M':
            if (i + 7 < raw.length && raw[i + 2] == '+') {
              final value = int.tryParse(
                raw.substring(i + 4, i + 8),
                radix: 16,
              );
              if (value != null) {
                buffer.writeCharCode(value);
                i += 8;
                continue;
              }
            }
            break;
        }
        flush();
        final end = raw.indexOf(';', i);
        if (end == -1) {
          i += 2;
          continue;
        }
        final directive = raw.substring(i + 1, end);
        if (directive.isNotEmpty &&
            (directive[0] == 'S' || directive[0] == 's')) {
          final stack = _Stack.parse(directive.substring(1));
          if (stack != null) {
            paragraphs.last.add(
              _Frag(text: '', style: style.copy(), stack: stack),
            );
          }
        } else {
          style = style.applying(directive);
          if (directive.isNotEmpty && directive[0] == 'p') {
            paragraphs.last = [
              for (final frag in paragraphs.last)
                _Frag(
                  text: frag.text,
                  style: frag.style.copy(
                    firstIndent: style.firstIndent,
                    leftIndent: style.leftIndent,
                    rightIndent: style.rightIndent,
                    hAlign: style.hAlign,
                  ),
                  stack: frag.stack,
                ),
            ];
          }
        }
        i = end + 1;
        continue;
      }
      if (char == '{') {
        flush();
        saved.add(style.copy());
        i++;
        continue;
      }
      if (char == '}') {
        flush();
        if (saved.isNotEmpty) style = saved.removeLast();
        i++;
        continue;
      }
      buffer.write(char);
      i++;
    }
    flush();
    if (paragraphs.length == 1 && paragraphs.first.isEmpty) {
      paragraphs.first.add(_Frag(text: '', style: _Style()));
    }
    return paragraphs;
  }
}

/// Readable MTEXT content: codes removed, `\P` is a newline, `\U+` is a glyph.
String decodeMTextPlain(String raw) {
  final buffer = StringBuffer();
  var i = 0;
  while (i < raw.length) {
    final char = raw[i];
    if (char == '\\' && i + 1 < raw.length) {
      final code = raw[i + 1];
      switch (code) {
        case 'P':
          buffer.write('\n');
          i += 2;
          continue;
        case '~':
          buffer.write(' ');
          i += 2;
          continue;
        case '\\':
        case '{':
        case '}':
          buffer.write(code);
          i += 2;
          continue;
        case 'L':
        case 'l':
        case 'O':
        case 'o':
        case 'K':
        case 'k':
          i += 2;
          continue;
        case 'U':
          if (i + 6 < raw.length && raw[i + 2] == '+') {
            final value = int.tryParse(raw.substring(i + 3, i + 7), radix: 16);
            if (value != null) {
              buffer.writeCharCode(value);
              i += 7;
              continue;
            }
          }
          break;
        case 'M':
          if (i + 7 < raw.length && raw[i + 2] == '+') {
            final value = int.tryParse(raw.substring(i + 4, i + 8), radix: 16);
            if (value != null) {
              buffer.writeCharCode(value);
              i += 8;
              continue;
            }
          }
          break;
      }
      final end = raw.indexOf(';', i);
      if (end == -1) {
        i += 2;
        continue;
      }
      final directive = raw.substring(i + 1, end);
      if (directive.isNotEmpty &&
          (directive[0] == 'S' || directive[0] == 's')) {
        final stack = _Stack.parse(directive.substring(1));
        if (stack != null) {
          buffer.write(stack.upper);
          if (stack.kind != _StackKind.none) buffer.write('/');
          buffer.write(stack.lower);
        }
      }
      i = end + 1;
      continue;
    }
    if (char == '{' || char == '}') {
      i++;
      continue;
    }
    buffer.write(char);
    i++;
  }
  return buffer.toString();
}

/// Puts [plain] back into [raw], keeping the codes around the first glyphs.
///
/// `\pxqc;外墙` stays `\pxqc;…` after a content edit. Codes before the first
/// glyph and braces after the last glyph are kept; `\P` between glyphs is
/// rebuilt from newlines in [plain].
String replaceMTextPlain(String raw, String plain) {
  final encoded = plain.replaceAll('\n', r'\P');
  if (decodeMTextPlain(raw) == plain) return raw;
  var i = 0;
  var first = -1;
  var lastEnd = -1;
  while (i < raw.length) {
    final char = raw[i];
    if (char == '\\' && i + 1 < raw.length) {
      final code = raw[i + 1];
      switch (code) {
        case 'P':
        case '~':
        case '\\':
        case '{':
        case '}':
        case 'L':
        case 'l':
        case 'O':
        case 'o':
        case 'K':
        case 'k':
          i += 2;
          continue;
        case 'U':
          if (i + 6 < raw.length && raw[i + 2] == '+') {
            final value = int.tryParse(raw.substring(i + 3, i + 7), radix: 16);
            if (value != null) {
              if (first < 0) first = i;
              lastEnd = i + 7;
              i += 7;
              continue;
            }
          }
          break;
        case 'M':
          if (i + 7 < raw.length && raw[i + 2] == '+') {
            final value = int.tryParse(raw.substring(i + 4, i + 8), radix: 16);
            if (value != null) {
              if (first < 0) first = i;
              lastEnd = i + 8;
              i += 8;
              continue;
            }
          }
          break;
      }
      final end = raw.indexOf(';', i);
      if (end == -1) {
        i += 2;
        continue;
      }
      final directive = raw.substring(i + 1, end);
      if (directive.isNotEmpty &&
          (directive[0] == 'S' || directive[0] == 's')) {
        if (first < 0) first = i;
        lastEnd = end + 1;
      }
      i = end + 1;
      continue;
    }
    if (char == '{' || char == '}') {
      i++;
      continue;
    }
    if (first < 0) first = i;
    lastEnd = i + 1;
    i++;
  }
  if (first < 0) return '$raw$encoded';
  return '${raw.substring(0, first)}$encoded${raw.substring(lastEnd)}';
}

/// Whether a line may break before or after [rune] without a space.
///
/// Covers Han, kana, Hangul and the CJK punctuation/fullwidth blocks, which
/// are all set with glyph advances wide enough that a note wraps per glyph.
bool _isCjkRune(int rune) =>
    (rune >= 0x1100 && rune <= 0x11FF) || // Hangul Jamo
    (rune >= 0x2E80 && rune <= 0x303F) || // radicals and CJK punctuation
    (rune >= 0x3040 && rune <= 0x30FF) || // kana
    (rune >= 0x3130 && rune <= 0x318F) || // Hangul compatibility Jamo
    (rune >= 0x3400 && rune <= 0x4DBF) || // CJK extension A
    (rune >= 0x4E00 && rune <= 0x9FFF) || // CJK unified ideographs
    (rune >= 0xA960 && rune <= 0xA97F) || // Hangul Jamo extended A
    (rune >= 0xAC00 && rune <= 0xD7AF) || // Hangul syllables
    (rune >= 0xD7B0 && rune <= 0xD7FF) || // Hangul Jamo extended B
    (rune >= 0xF900 && rune <= 0xFAFF) || // CJK compatibility ideographs
    (rune >= 0xFE30 && rune <= 0xFE4F) || // CJK compatibility forms
    (rune >= 0xFF00 && rune <= 0xFF60) || // fullwidth forms
    (rune >= 0xFFE0 && rune <= 0xFFE6) ||
    (rune >= 0x20000 && rune <= 0x3FFFF); // CJK extension B and beyond

class _Frag {
  const _Frag({required this.text, required this.style, this.stack});

  final String text;
  final _Style style;
  final _Stack? stack;

  _Frag withText(String value) =>
      _Frag(text: value, style: style, stack: stack);
}

enum _StackKind { bar, slash, none }

class _Stack {
  const _Stack(this.upper, this.lower, this.kind);

  final String upper;
  final String lower;
  final _StackKind kind;

  static _Stack? parse(String rest) {
    final hash = rest.indexOf('#');
    final slash = rest.indexOf('/');
    final caret = rest.indexOf('^');
    var at = -1;
    var kind = _StackKind.none;
    if (hash >= 0 &&
        (slash < 0 || hash < slash) &&
        (caret < 0 || hash < caret)) {
      at = hash;
      kind = _StackKind.bar;
    } else if (slash >= 0 && (caret < 0 || slash < caret)) {
      at = slash;
      kind = _StackKind.slash;
    } else if (caret >= 0) {
      at = caret;
    }
    if (at < 0) return null;
    return _Stack(rest.substring(0, at), rest.substring(at + 1), kind);
  }
}

/// Repairs an MTEXT `\f` font name that was written in a legacy code page.
///
/// Some CAD writers store the family as code-page bytes even inside the
/// UTF-16 MTEXT string, so the reader sees `·s²Ó©úÅé` where the drawing meant
/// 新細明體. Only a name made of high bytes is a candidate: an ASCII name and a
/// name that is already Unicode pass through, and a decode that does not
/// produce ideographs keeps the recorded name.
///
/// GBK is tried first because a GBK family name often has a valid but wrong
/// Big5 reading, while Big5 bytes are frequently rejected by GBK outright.
String decodeLegacyFontName(String raw) {
  if (raw.isEmpty) return raw;
  final bytes = <int>[];
  for (final rune in raw.runes) {
    // Above Latin-1 the string already is a decoded family name.
    if (rune > 0xFF) return raw;
    bytes.add(rune);
  }
  if (!bytes.any((byte) => byte >= 0x80)) return raw;
  for (final page in const [gbk, big5]) {
    try {
      final decoded = page.decode(bytes);
      if (_looksLikeCjkFamily(decoded)) return decoded;
    } catch (_) {
      // Not this code page; try the next one.
    }
  }
  return raw;
}

/// A decoded name counts only when it reads as a family: ideographs, with
/// ASCII and fullwidth punctuation allowed for `@宋体` and `Arial (中文)`.
bool _looksLikeCjkFamily(String name) {
  var hasIdeograph = false;
  for (final rune in name.runes) {
    if (_isIdeograph(rune)) {
      hasIdeograph = true;
      continue;
    }
    if (rune < 0x80) continue;
    if (rune >= 0xFF00 && rune <= 0xFF65) continue;
    return false;
  }
  return hasIdeograph;
}

bool _isIdeograph(int rune) =>
    (rune >= 0x3400 && rune <= 0x9FFF) ||
    (rune >= 0xF900 && rune <= 0xFAFF) ||
    (rune >= 0x20000 && rune <= 0x2FA1F);

class _Style {
  _Style({
    this.height,
    this.heightScale,
    this.bold = false,
    this.italic = false,
    this.font = '',
    this.color,
    this.widthFactor = 1,
    this.obliqueAngle = 0,
    this.tracking = 1,
    this.underline = false,
    this.overline = false,
    this.strike = false,
    this.align = 0,
    this.firstIndent = 0,
    this.leftIndent = 0,
    this.rightIndent = 0,
    this.hAlign,
  });

  final double? height;
  final double? heightScale;
  final bool bold;
  final bool italic;
  final String font;
  final int? color;
  final double widthFactor;
  final double obliqueAngle;
  final double tracking;
  final bool underline;
  final bool overline;
  final bool strike;

  /// `\A`: 0 bottom, 1 centre, 2 top of the line.
  final int align;
  final double firstIndent;
  final double leftIndent;
  final double rightIndent;
  final TextHAlign? hAlign;

  _Style copy({
    double? height,
    double? heightScale,
    bool? bold,
    bool? italic,
    String? font,
    int? color,
    double? widthFactor,
    double? obliqueAngle,
    double? tracking,
    bool? underline,
    bool? overline,
    bool? strike,
    int? align,
    double? firstIndent,
    double? leftIndent,
    double? rightIndent,
    TextHAlign? hAlign,
    bool clearHeight = false,
    bool clearHeightScale = false,
    bool clearColor = false,
    bool clearHAlign = false,
  }) => _Style(
    height: clearHeight ? null : (height ?? this.height),
    heightScale: clearHeightScale ? null : (heightScale ?? this.heightScale),
    bold: bold ?? this.bold,
    italic: italic ?? this.italic,
    font: font ?? this.font,
    color: clearColor ? null : (color ?? this.color),
    widthFactor: widthFactor ?? this.widthFactor,
    obliqueAngle: obliqueAngle ?? this.obliqueAngle,
    tracking: tracking ?? this.tracking,
    underline: underline ?? this.underline,
    overline: overline ?? this.overline,
    strike: strike ?? this.strike,
    align: align ?? this.align,
    firstIndent: firstIndent ?? this.firstIndent,
    leftIndent: leftIndent ?? this.leftIndent,
    rightIndent: rightIndent ?? this.rightIndent,
    hAlign: clearHAlign ? null : (hAlign ?? this.hAlign),
  );

  _Style applying(String directive) {
    if (directive.isEmpty) return this;
    final code = directive[0];
    final rest = directive.substring(1);
    switch (code) {
      case 'f':
      case 'F':
        final name = rest.split('|').first;
        return copy(
          bold: rest.contains('|b1') || rest.contains('|B1'),
          italic: rest.contains('|i1') || rest.contains('|I1'),
          font: decodeLegacyFontName(name),
        );
      case 'H':
      case 'h':
        final relative = rest.toLowerCase().endsWith('x');
        final value = double.tryParse(rest.replaceAll(RegExp('[xX]'), ''));
        if (relative) {
          return copy(heightScale: value, clearHeight: true);
        }
        return copy(height: value, clearHeightScale: true);
      case 'C':
      case 'c':
        return copy(color: int.tryParse(rest));
      case 'W':
      case 'w':
        return copy(widthFactor: double.tryParse(rest) ?? widthFactor);
      case 'Q':
      case 'q':
        final degrees = double.tryParse(rest);
        return copy(
          obliqueAngle: degrees == null
              ? obliqueAngle
              : degrees * math.pi / 180,
        );
      case 'T':
      case 't':
        return copy(tracking: double.tryParse(rest) ?? tracking);
      case 'A':
      case 'a':
        return copy(align: int.tryParse(rest) ?? align);
      case 'p':
        return _applyParagraph(rest);
      default:
        return this;
    }
  }

  _Style _applyParagraph(String rest) {
    var i = 0;
    var first = firstIndent;
    var left = leftIndent;
    var right = rightIndent;
    var alignH = hAlign;
    while (i < rest.length) {
      final c = rest[i].toLowerCase();
      if (c == 'x') {
        i++;
        continue;
      }
      if (c == 'q' && i + 1 < rest.length) {
        alignH = switch (rest[i + 1].toLowerCase()) {
          'c' => TextHAlign.center,
          'r' => TextHAlign.right,
          _ => TextHAlign.left,
        };
        i += 2;
        continue;
      }
      if (c == 't') break;
      if (c == 'i' || c == 'l' || c == 'r') {
        var end = i + 1;
        if (end < rest.length && (rest[end] == '-' || rest[end] == '+')) {
          end++;
        }
        while (end < rest.length &&
            ((rest.codeUnitAt(end) >= 48 && rest.codeUnitAt(end) <= 57) ||
                rest[end] == '.')) {
          end++;
        }
        final value = double.tryParse(rest.substring(i + 1, end));
        if (value != null) {
          if (c == 'i') first = value;
          if (c == 'l') left = value;
          if (c == 'r') right = value;
        }
        i = end;
        continue;
      }
      i++;
    }
    return copy(
      firstIndent: first,
      leftIndent: left,
      rightIndent: right,
      hAlign: alignH,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is _Style &&
      other.height == height &&
      other.heightScale == heightScale &&
      other.bold == bold &&
      other.italic == italic &&
      other.font == font &&
      other.color == color &&
      other.widthFactor == widthFactor &&
      other.obliqueAngle == obliqueAngle &&
      other.tracking == tracking &&
      other.underline == underline &&
      other.overline == overline &&
      other.strike == strike &&
      other.align == align;

  @override
  int get hashCode => Object.hash(
    height,
    heightScale,
    bold,
    italic,
    font,
    color,
    widthFactor,
    underline,
    overline,
    strike,
    align,
  );
}
