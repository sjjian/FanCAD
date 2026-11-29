import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

/// Maps a drawing STYLE font name onto a system face.
///
/// SHX strokes go through the scene builder's font table. This map still
/// picks a TTF for CJK notes that SHX cannot stroke.
class DrawingFontMap {
  const DrawingFontMap();

  static final _cjk = RegExp(
    r'[\u3000-\u303f\u3040-\u30ff\u3400-\u4dbf\u4e00-\u9fff\uf900-\ufaff]',
  );
  static final _capRatios = <String, double>{};

  /// Cap height as a fraction of the em size when the face cannot be measured.
  static const double nominalCapRatio = 0.72;

  static bool containsCjk(String text) => _cjk.hasMatch(text);

  String resolve({
    required String styleFont,
    required String bigFont,
    required String text,
  }) {
    // A style's big font is its CJK companion, not a replacement for the
    // Latin face. Taking the CJK face for every run of a style that has one
    // made a Latin run paint wider than the width MTEXT measured while
    // wrapping (that width comes from the Latin face), so the line ran past
    // its rectangle and its own continuation runs overlapped it. Only text
    // that really has CJK glyphs uses the CJK face.
    if (containsCjk(text)) return cjkFamily;
    final mapped = familyFromName(styleFont);
    if (mapped != null) return mapped;
    if (_isShx(styleFont)) return latinFallback;
    if (styleFont.isEmpty) return latinFallback;
    return styleFont;
  }

  /// Cap-height of [family] as a fraction of em size.
  double capRatioOf(String family) =>
      _capRatios.putIfAbsent(family, () => _measureCapRatio(family));

  static double _measureCapRatio(String family) {
    const em = 100.0;
    final builder = ui.ParagraphBuilder(
      ui.ParagraphStyle(fontFamily: family, fontSize: em),
    )..addText('H');
    final paragraph = builder.build()
      ..layout(const ui.ParagraphConstraints(width: 1000));
    final boxes = paragraph.getBoxesForRange(0, 1);
    if (boxes.isEmpty) return nominalCapRatio;
    final ratio = (boxes.first.bottom - boxes.first.top) / em;
    // The engine reports the line box on some backends rather than the ink of
    // `H`. A line box is wider than 1 em and cannot size text: using it drew
    // every Latin label at about two thirds of its CAD height, which also kept
    // lines that GstarCAD wraps inside their rectangle on one long run here.
    // A cap height never exceeds the em, so a larger ratio is a line box.
    if (!ratio.isFinite || ratio < 0.4 || ratio > 1.02) return nominalCapRatio;
    return ratio;
  }

  String get cjkFamily => switch (defaultTargetPlatform) {
    TargetPlatform.macOS || TargetPlatform.iOS => 'PingFang SC',
    TargetPlatform.windows => 'Microsoft YaHei',
    TargetPlatform.linux => 'Noto Sans CJK SC',
    _ => 'sans-serif',
  };

  String get latinFallback => switch (defaultTargetPlatform) {
    TargetPlatform.macOS || TargetPlatform.iOS => 'Helvetica Neue',
    _ => 'Arial',
  };

  /// Arial.ttf, 宋体, times → a system family the shaper already knows.
  String? familyFromName(String raw) {
    final trimmed = raw.trim();
    // Any `.shx` is a stroke font: the shaper has no face for it, and the
    // stem is not a family name. Returning `isocp` for `isocp.shx` painted
    // the run with the engine's last-resort face while MTEXT measured the
    // wrap with the Latin fallback, so the two widths disagreed.
    if (trimmed.toLowerCase().endsWith('.shx')) return null;
    final stem = trimmed
        .split(RegExp(r'[/\\]'))
        .last
        .replaceAll(RegExp(r'\.(ttf|otf|ttc)$', caseSensitive: false), '')
        .trim();
    if (stem.isEmpty) return null;
    final key = stem.toLowerCase();
    return switch (key) {
      'arial' => 'Arial',
      'times' || 'times new roman' || 'timesnr' => 'Times New Roman',
      'courier' || 'courier new' => 'Courier New',
      'calibri' => 'Calibri',
      'verdana' => 'Verdana',
      'tahoma' => 'Tahoma',
      'simsun' ||
      'song' ||
      '宋体' ||
      'nsimsun' => switch (defaultTargetPlatform) {
        TargetPlatform.macOS || TargetPlatform.iOS => 'Songti SC',
        TargetPlatform.windows => 'SimSun',
        _ => 'Noto Serif CJK SC',
      },
      'simhei' || 'hei' || '黑体' => switch (defaultTargetPlatform) {
        TargetPlatform.macOS || TargetPlatform.iOS => 'Heiti SC',
        TargetPlatform.windows => 'SimHei',
        _ => 'Noto Sans CJK SC',
      },
      'microsoft yahei' || '微软雅黑' || 'msyh' => 'Microsoft YaHei',
      'pingfang' || 'pingfang sc' => 'PingFang SC',
      // MTEXT `\f` names are repaired from the legacy code page, so a
      // Traditional drawing arrives here as 新細明體 rather than mojibake.
      // Map the common families so the run uses the face the drawing meant.
      '新細明體' ||
      '細明體' ||
      '新细明体' ||
      '细明体' ||
      'pmingliu' ||
      'mingliu' => switch (defaultTargetPlatform) {
        TargetPlatform.macOS || TargetPlatform.iOS => 'Songti TC',
        TargetPlatform.windows => 'PMingLiU',
        _ => 'Noto Serif CJK TC',
      },
      '標楷體' ||
      '标楷体' ||
      'dfkai-sb' ||
      'kaiti' ||
      '楷体' ||
      '楷體' => switch (defaultTargetPlatform) {
        TargetPlatform.macOS || TargetPlatform.iOS => 'Kaiti TC',
        TargetPlatform.windows => 'DFKai-SB',
        _ => 'Noto Serif CJK TC',
      },
      '微軟正黑體' ||
      '微软正黑体' ||
      'microsoft jhenghei' ||
      'msjh' => switch (defaultTargetPlatform) {
        TargetPlatform.macOS || TargetPlatform.iOS => 'PingFang TC',
        TargetPlatform.windows => 'Microsoft JhengHei',
        _ => 'Noto Sans CJK TC',
      },
      '仿宋' ||
      'fangsong' ||
      'fangsong_gb2312' => switch (defaultTargetPlatform) {
        TargetPlatform.macOS || TargetPlatform.iOS => 'STFangsong',
        TargetPlatform.windows => 'FangSong',
        _ => 'Noto Serif CJK SC',
      },
      _ => _isShx(stem) ? null : stem,
    };
  }

  static bool _isShx(String name) {
    final key = name.toLowerCase();
    if (key.endsWith('.shx')) return true;
    return const {
      'txt',
      'simplex',
      'italic',
      'monotxt',
      'romanc',
      'romand',
      'romans',
      'romant',
      'scripts',
      'gbcbig',
      'hztxt',
      'bigfont',
    }.contains(key);
  }
}
