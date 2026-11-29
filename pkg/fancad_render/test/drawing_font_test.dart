import 'dart:io';

import 'package:fancad_render/testing.dart';
import 'package:fancad_test/fancad_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const map = DrawingFontMap();

  eachCase(
    [
      (
        name: 'CJK notes pick a CJK face even when the style is txt.shx',
        styleFont: 'txt',
        bigFont: '',
        text: '开槽',
        want: map.cjkFamily,
      ),
      (
        name: 'a CJK bigFont leaves ASCII on the Latin face',
        styleFont: 'txt.shx',
        bigFont: 'gbcbig.shx',
        text: 'ABC',
        want: map.latinFallback,
      ),
      (
        name: 'a CJK bigFont still picks a CJK face for CJK glyphs',
        styleFont: 'txt.shx',
        bigFont: 'gbcbig.shx',
        text: '開槽',
        want: map.cjkFamily,
      ),
      (
        name: 'a TTF style name maps without inventing a missing file',
        styleFont: 'arial.ttf',
        bigFont: '',
        text: 'Note',
        want: 'Arial',
      ),
      (
        name: 'a Latin SHX style falls back to the system face',
        styleFont: 'txt',
        bigFont: '',
        text: 'NOTE',
        want: map.latinFallback,
      ),
      (
        name: 'an unlisted SHX font is still a stroke face, not a family',
        styleFont: 'isocp.shx',
        bigFont: '',
        text: 'NOTE',
        want: map.latinFallback,
      ),
    ],
    (row) {
      expect(
        map.resolve(
          styleFont: row.styleFont,
          bigFont: row.bigFont,
          text: row.text,
        ),
        row.want,
      );
    },
  );

  test('a line box never sizes text', () async {
    // The engine reports the line box for `getBoxesForRange` on some
    // backends (Arial measures 1.15 em). Trusting it drew Latin labels at
    // two thirds of their CAD height, so a note that a CAD application wraps
    // inside its rectangle stayed on one long run here.
    const path = '/System/Library/Fonts/Supplemental/Arial Bold.ttf';
    if (!File(path).existsSync()) {
      markTestSkipped('no system Latin font to measure');
      return;
    }
    final loader = FontLoader('ProbeLineBox')
      ..addFont(
        Future.value(ByteData.sublistView(File(path).readAsBytesSync())),
      );
    await loader.load();

    expect(
      map.capRatioOf('ProbeLineBox'),
      inInclusiveRange(0.6, 0.95),
      reason: 'a cap height never fills the whole em box',
    );
  });
}
