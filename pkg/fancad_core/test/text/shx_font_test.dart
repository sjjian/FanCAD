import 'dart:convert';
import 'dart:typed_data';

import 'package:fancad_core/src/core.dart';
import 'package:test/test.dart';

List<int> _u16(int value) => [value & 0xFF, (value >> 8) & 0xFF];

List<int> _u32(int value) => [
  value & 0xFF,
  (value >> 8) & 0xFF,
  (value >> 16) & 0xFF,
  (value >> 24) & 0xFF,
];

/// A real-layout `AutoCAD-86 unifont` buffer.
///
/// `count` includes the header record, and every glyph carries a
/// NUL-terminated name (empty is fine) before its command bytes.
Uint8List _unifont({
  String header = 'AutoCAD-86 unifont 1.0',
  String fontName = 'TXT',
  int above = 8,
  int below = 2,
  int mode = 2,
  List<(int code, String name, List<int> shape)> glyphs = const [],
}) {
  final record = <int>[
    ...latin1.encode(fontName),
    0,
    above,
    below,
    mode,
    0,
    0,
    0,
  ];
  final out = <int>[
    ...latin1.encode(header),
    0x0D,
    0x0A,
    0x1A,
    ..._u32(glyphs.length + 1),
    ..._u16(record.length),
    ...record,
  ];
  for (final (code, name, shape) in glyphs) {
    final payload = <int>[...latin1.encode(name), 0, ...shape];
    out
      ..addAll(_u16(code))
      ..addAll(_u16(payload.length))
      ..addAll(payload);
  }
  return Uint8List.fromList(out);
}

/// A real-layout `AutoCAD-86 shapes` buffer: a table, then the payloads.
Uint8List _shapes(List<(int, String, List<int>)> glyphs) {
  final payloads = <List<int>>[];
  for (final (_, name, shape) in glyphs) {
    payloads.add([...latin1.encode(name), 0, ...shape]);
  }
  final out = <int>[
    ...latin1.encode('AutoCAD-86 shapes 1.0'),
    0x0D,
    0x0A,
    0x1A,
    ..._u16(glyphs.first.$1),
    ..._u16(glyphs.last.$1),
    ..._u16(glyphs.length),
  ];
  for (var i = 0; i < glyphs.length; i++) {
    out
      ..addAll(_u16(glyphs[i].$1))
      ..addAll(_u16(payloads[i].length));
  }
  for (final payload in payloads) {
    out.addAll(payload);
  }
  return Uint8List.fromList(out);
}

void main() {
  test('parse reads the header record and a glyph advance', () {
    final font = ShxFont.parse(
      _unifont(
        above: 8,
        below: 3,
        glyphs: [
          (65, '', [1, 0x20, 0x40, 0]),
          (66, 'B', [1, 0x40, 0]),
        ],
      ),
    );

    expect(font.isEmpty, isFalse);
    expect(font.header, contains('AutoCAD-86'));
    expect(font.above, 8);
    expect(font.below, 3);
    expect(font.glyph(65)?.name, isEmpty);
    expect(font.glyph(66)?.name, 'B');
    // Pen down, right 2, right 4: the pen ends at 6 font units.
    expect(font.measureWidth('A', height: 8), closeTo(6, 1e-9));
    expect(font.measureWidth('AB', height: 8), closeTo(10, 1e-9));

    final strokes = font.layout(
      'A',
      origin: const Vec2(1, 2),
      height: 8,
      rotation: 0,
    );
    expect(strokes, isNotEmpty);
    expect(strokes.first.length, greaterThanOrEqualTo(2));
  });

  test('the 0x0E conditional only skips in a dual font drawn horizontally', () {
    final dual = ShxFont.parse(
      _unifont(
        above: 8,
        mode: 2,
        glyphs: [
          (65, '', [1, 0x0E, 0x20, 0x40, 0]),
        ],
      ),
    );
    expect(dual.measureWidth('A', height: 8), closeTo(4, 1e-9));

    final horizontalOnly = ShxFont.parse(
      _unifont(
        above: 8,
        mode: 0,
        glyphs: [
          (65, '', [1, 0x0E, 0x20, 0x40, 0]),
        ],
      ),
    );
    expect(horizontalOnly.measureWidth('A', height: 8), closeTo(6, 1e-9));
  });

  test('scale, displacement and vector opcodes move the pen', () {
    final font = ShxFont.parse(
      _unifont(
        above: 8,
        glyphs: [
          // Divide the scale by two, then a length-2 vector: 1 unit.
          (65, '', [3, 2, 1, 0x20, 0]),
          // Pen up, then a signed (7, 3) displacement.
          (66, '', [2, 8, 7, 3, 0]),
        ],
      ),
    );
    expect(font.measureWidth('A', height: 8), closeTo(1, 1e-9));
    expect(font.measureWidth('B', height: 8), closeTo(7, 1e-9));
  });

  test('a zero-count table or a nameless payload cannot invent a metric', () {
    final emptyTable = ShxFont.parse(_unifont(glyphs: const []));
    expect(emptyTable.isEmpty, isTrue);

    final nameless = ShxFont.parse(
      _unifont(
        glyphs: [
          (67, '', [1, 0x40, 0]),
        ],
      ),
    );
    expect(nameless.glyph(67)?.name, isEmpty);
    expect(nameless.glyph(67)?.commands, isNotEmpty);
  });

  test('truncated or headerless buffers stay empty', () {
    expect(ShxFont.parse(Uint8List.fromList([1, 2, 3])).isEmpty, isTrue);
    expect(ShxFont.parse(Uint8List(0)).isEmpty, isTrue);
    final noSub = Uint8List.fromList(List<int>.filled(30, 65));
    expect(ShxFont.parse(noSub).isEmpty, isTrue);
  });

  test('a truncated unifont after the header cannot invent glyphs', () {
    final bytes = Uint8List.fromList([
      ...latin1.encode('AutoCAD-86 unifont 1.0'),
      0x1A,
      1,
      2,
    ]);
    final font = ShxFont.parse(bytes);
    expect(font.header, contains('AutoCAD-86'));
    expect(font.isEmpty, isTrue);
    expect(font.glyph(65), isNull);
  });

  test('a bigfont is listed but not decoded yet', () {
    final font = ShxFont.parse(
      Uint8List.fromList([
        ...latin1.encode('AutoCAD-86 bigfont 1.0'),
        0x1A,
        8,
        0,
        0,
        0,
      ]),
    );
    expect(font.header, contains('bigfont'));
    expect(font.isEmpty, isTrue);
  });

  test('a shapes file reads its table and payloads', () {
    final font = ShxFont.parse(
      _shapes([
        (130, 'TRACK1', [1, 0x10, 0]),
        (131, 'ZIG', [1, 0x20, 0]),
      ]),
    );

    expect(font.isShapeFile, isTrue);
    expect(font.glyph(130)?.name, 'TRACK1');
    expect(font.glyph(131)?.name, 'ZIG');
    expect(font.glyph(130)?.commands, isNotEmpty);
    final strokes = font.layoutGlyph(
      font.glyph(130)!,
      origin: Vec2.zero(),
      height: 4,
    );
    expect(strokes, isNotEmpty);
    expect(strokes.first.last.x, closeTo(4, 1e-9));
  });

  test('a hand-built glyph without an advance uses its rightmost point', () {
    final font = ShxFont(
      header: 'txt',
      above: 1,
      glyphs: {
        65: const ShxGlyph(
          code: 65,
          name: 'A',
          commands: [
            ShxDraw(to: Vec2(0, 0), penDown: true),
            ShxDraw(to: Vec2(1, 1), penDown: true),
          ],
        ),
      },
    );
    expect(font.layout('A', origin: Vec2.zero(), height: 10), isNotEmpty);
    expect(font.measureWidth('A', height: 10), closeTo(10, 1e-9));
    expect(font.measureWidth('AA', height: 10), closeTo(20, 1e-9));
  });

  test('missing glyphs advance the cursor without throwing', () {
    final font = ShxFont(header: 'txt', above: 8, glyphs: const {});
    expect(font.layout('AB', origin: Vec2.zero(), height: 10), isEmpty);
    expect(font.measureWidth('AB', height: 8), closeTo(9.6, 1e-9));
  });

  test('an unknown code uses the question-mark glyph', () {
    final font = ShxFont(
      header: 'txt',
      above: 0,
      glyphs: {
        0x3F: const ShxGlyph(
          code: 0x3F,
          name: 'Q',
          commands: [
            ShxDraw(to: Vec2.zero(), penDown: true),
            ShxDraw(to: Vec2(1, 1), penDown: true),
          ],
        ),
      },
    );

    expect(font.glyph(65), isNull);
    expect(font.glyph(0x3F)?.name, 'Q');
    final strokes = font.layout('A', origin: Vec2.zero(), height: 10);
    expect(strokes, isNotEmpty);
    expect(strokes.first.last, const Vec2(10, 10));
  });
}
