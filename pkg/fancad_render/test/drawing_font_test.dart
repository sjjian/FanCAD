import 'package:fancad_render/fancad_render.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const fonts = DrawingFontMap();

  test('a repaired Traditional CJK family maps to a system face', () {
    final family = fonts.familyFromName('新細明體');
    expect(family, isNotNull);
    expect(family, isNot('新細明體'));
    expect(fonts.familyFromName('標楷體'), isNotNull);
    expect(fonts.familyFromName('微软雅黑'), 'Microsoft YaHei');
    expect(fonts.familyFromName('宋体'), isNotNull);
  });

  test('an unknown ASCII name stays as recorded', () {
    expect(fonts.familyFromName('MyCompanyFont'), 'MyCompanyFont');
    expect(fonts.familyFromName('isocp.shx'), isNull);
  });
}
