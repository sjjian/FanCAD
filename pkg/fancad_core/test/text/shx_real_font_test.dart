import 'dart:io';

import 'package:fancad_core/src/core.dart';
import 'package:test/test.dart';

/// A local CAD font folder, when one is installed.
///
/// The synthetic fixtures above describe the format; this test proves the
/// parser still reads the files a CAD application ships. It is skipped on a
/// machine without one, which is the normal case in CI.
String? _fontFolder() {
  final override = Platform.environment['FANCAD_SHX_FIXTURES']?.trim();
  if (override != null && override.isNotEmpty) return override;
  const candidates = [
    '/Applications/gstarcad.app/Contents/Resources/Fonts',
    '/Applications/Autodesk/AutoCAD 2024/AutoCAD 2024.app/Contents/Resources/Fonts',
    r'C:\Program Files\Gstarsoft\GstarCAD 2024\Fonts',
  ];
  for (final path in candidates) {
    if (Directory(path).existsSync()) return path;
  }
  return null;
}

void main() {
  final folder = _fontFolder();
  final txt = folder == null ? null : File('$folder/txt.shx');

  test('a real unifont parses its header, metrics and glyphs', () {
    if (txt == null || !txt.existsSync()) {
      markTestSkipped('no CAD font folder on this machine');
      return;
    }
    final font = ShxFont.parse(txt.readAsBytesSync());

    expect(font.isEmpty, isFalse);
    expect(font.glyphs.length, greaterThan(200));
    expect(font.above, greaterThan(1));
    expect(font.glyph(65), isNotNull);
    expect(font.measureWidth('A', height: font.above), greaterThan(0));
    expect(
      font.layout('NOTE', origin: Vec2.zero(), height: font.above),
      isNotEmpty,
    );
  });

  test('a real shape file reads its table and names', () {
    final file = folder == null ? null : File('$folder/ltypeshp.shx');
    if (file == null || !file.existsSync()) {
      markTestSkipped('no shape file on this machine');
      return;
    }
    final font = ShxFont.parse(file.readAsBytesSync());

    expect(font.isShapeFile, isTrue);
    expect(font.glyphs, isNotEmpty);
    expect(font.glyphs.values.map((glyph) => glyph.name), contains('BOX'));
  });

  test('a real Big5 and a real GBK big font map Chinese runes', () {
    if (folder == null) {
      markTestSkipped('no CAD font folder on this machine');
      return;
    }
    final traditional = File('$folder/chineset.shx');
    if (traditional.existsSync()) {
      final font = ShxFont.parse(
        traditional.readAsBytesSync(),
        fileName: 'chineset.shx',
      );
      expect(font.isBigFont, isTrue);
      expect(font.glyphCount, greaterThan(5000));
      expect(font.above, greaterThan(0));
      // 導 is Traditional-only; Big5 has it, GBK does not.
      expect(font.glyphForRune(0x5C0E), isNotNull);
    }
    final simplified = File('$folder/gbcbig.shx');
    if (simplified.existsSync()) {
      final font = ShxFont.parse(
        simplified.readAsBytesSync(),
        fileName: 'gbcbig.shx',
      );
      expect(font.isBigFont, isTrue);
      expect(font.glyphForRune(0x4E2D), isNotNull);
    }
  });
}
