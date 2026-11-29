import 'dart:ui' as ui;

import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('plot pixel size keeps the frame aspect', () {
    expect(plotPixelSize(const Bounds2(0, 0, 20, 10), 2048).width, 2048);
    expect(plotPixelSize(const Bounds2(0, 0, 20, 10), 2048).height, 1024);
    expect(plotPixelSize(const Bounds2(0, 0, 10, 20), 2048).height, 2048);
  });

  test('a plot png uses the retained scene pipeline and draws ink', () async {
    final document = CadDocument()
      ..addEntity(const LineEntity(id: 1, start: Vec2(1, 1), end: Vec2(9, 9)))
      ..addEntity(const TextEntity(id: 2, position: Vec2(1, 8), content: 'Hi'));

    final bytes = await renderPlotPng(
      document: document,
      frame: const Bounds2(0, 0, 10, 10),
      layers: {'0'},
      longEdge: 64,
    );

    expect(bytes.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]);
    final codec = await ui.instantiateImageCodec(bytes);
    final decoded = await codec.getNextFrame();
    final image = decoded.image;
    addTearDown(image.dispose);
    expect(image.width, 64);
    expect(image.height, 64);

    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    expect(data, isNotNull);
    var ink = 0;
    for (var i = 0; i < data!.lengthInBytes; i += 4) {
      if (data.getUint8(i) < 250 ||
          data.getUint8(i + 1) < 250 ||
          data.getUint8(i + 2) < 250) {
        ink++;
      }
    }
    expect(ink, greaterThan(0));
  });
}
