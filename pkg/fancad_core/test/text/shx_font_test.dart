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

/// A real-layout `AutoCAD-86 bigfont` buffer.
///
/// The first u16 is the header-record length, the second the table size. Each
/// table entry points at a payload whose leading code (or name) is separated
/// from the commands by a NUL.
Uint8List _bigfont({
  String name = 'TEST',
  int above = 64,
  int mode = 2,
  required Map<int, List<int>> glyphs,
}) {
  final headerEnd = [
    ...latin1.encode('AutoCAD-86 bigfont 1.0'),
    0x0D,
    0x0A,
    0x1A,
  ];
  final record = [...latin1.encode(name), 0, above, 0, mode, 0];
  final payloads = <int, List<int>>{
    0: record,
    for (final entry in glyphs.entries)
      entry.key: [entry.key & 0xFF, (entry.key >> 8) & 0xFF, 0, ...entry.value],
  };
  final codes = [0, ...glyphs.keys];
  final tableStart = headerEnd.length + 6;
  var dataOffset = tableStart + codes.length * 8;
  final table = <int>[];
  final data = <int>[];
  for (final code in codes) {
    final payload = payloads[code]!;
    table
      ..addAll(_u16(code))
      ..addAll(_u16(payload.length))
      ..addAll(_u32(dataOffset));
    data.addAll(payload);
    dataOffset += payload.length;
  }
  return Uint8List.fromList([
    ...headerEnd,
    ..._u16(8),
    ..._u16(codes.length),
    ..._u16(0),
    ...table,
    ...data,
  ]);
}

void main() {
  test('a clockwise octant arc sweeps backward from its encoded octant', () {
    final font = ShxFont.parse(
      _unifont(
        glyphs: [
          (65, 'A', [1, 0x0A, 10, 0xD2, 0]),
        ],
      ),
    );
    final points = font.glyph(65)!.commands.map((command) => command.to);
    expect(points.any((point) => point.x < -2 && point.y > 0), isTrue);
    expect(points.last.x, closeTo(0, 1e-9));
    expect(points.last.y, closeTo(14.1421356237, 1e-9));
  });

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

  test('a truncated bigfont header stays empty', () {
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

  test(
    'a missing glyph stays missing even when the font has a question mark',
    () {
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
      expect(font.glyph(0x013F), isNull);
      expect(font.glyphForRune(65), isNull);
      expect(font.glyphForRune(0x3F)?.name, 'Q');
    },
  );

  test('a big font maps CJK runes through its code page', () {
    final font = ShxFont.parse(
      _bigfont(
        above: 64,
        glyphs: {
          0xD6D0: [1, 0x40, 0],
        },
      ),
      fileName: 'gbcbig.shx',
    );

    expect(font.isBigFont, isTrue);
    expect(font.above, 64);
    expect(font.glyphCount, greaterThan(0));
    // GBK 中 is D6D0.
    expect(font.glyphForRune(0x4E2D), isNotNull);
    expect(font.glyphForRune(0x4E2E), isNull);
    expect(font.measureWidth('中', height: 64), closeTo(4, 1e-9));

    final layout = font.layout('中', origin: Vec2.zero(), height: 64);
    expect(layout, isNotEmpty);
  });

  test('a Traditional name selects Big5 for the same rune', () {
    final font = ShxFont.parse(
      _bigfont(
        name: 'Traditional Chinese Font(CHINESET)',
        above: 48,
        glyphs: {
          0xA4A4: [1, 0x40, 0],
        },
      ),
    );

    expect(font.glyphForRune(0x4E2D), isNotNull);
    expect(font.glyphForRune(0x4E2D)?.code, 0xA4A4);
  });

  test('a legacy big font resolves GBK keys independently of Unicode', () {
    final font = ShxFont.parse(
      _bigfont(
        name: 'Simplified Chinese GBK',
        glyphs: {
          0x9AA8: [1, 0x40, 0],
          0xB9C7: [1, 0x50, 0],
        },
      ),
    );

    expect(font.glyph(0x9AA8)?.code, 0x9AA8);
    expect(font.glyphForRune(0x9AA8)?.code, 0xB9C7);
  });

  test('an unknown big font does not guess a Unicode mapping', () {
    final font = ShxFont.parse(
      _bigfont(
        glyphs: {
          0xD6D0: [1, 0x40, 0],
        },
      ),
    );

    expect(font.glyph(0xD6D0), isNotNull);
    expect(font.glyphForRune(0x4E2D), isNull);
  });
}
