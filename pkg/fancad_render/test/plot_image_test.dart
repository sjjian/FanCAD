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

  test('a rotated sheet swaps the png page, as the vector plot does', () async {
    final document = CadDocument();
    document.addLayout(
      const Layout(
        name: 'A3',
        blockName: '*Paper_Space',
        tabOrder: 1,
        paperWidth: 200,
        paperHeight: 100,
        plotRotation: 90,
      ),
    );
    document.setActiveLayout('A3');
    document.addEntity(
      const LineEntity(id: 1, start: Vec2(10, 10), end: Vec2(20, 14)),
      blockName: '*Paper_Space',
    );
    final layout = document.activeLayout;

    final bytes = await renderPlotPng(
      document: document,
      frame: Plotter.frame(document, layout: layout),
      layers: const {'0'},
      longEdge: 64,
      layout: layout,
    );
    final codec = await ui.instantiateImageCodec(bytes);
    final image = (await codec.getNextFrame()).image;
    addTearDown(image.dispose);
    expect(image.width, 32);
    expect(image.height, 64);

    // A mark at the bottom-left of the landscape sheet lands at the
    // bottom-right of the portrait page, exactly as the SVG twist does.
    final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    var minX = image.width;
    var minY = image.height;
    for (var y = 0; y < image.height; y++) {
      for (var x = 0; x < image.width; x++) {
        if (data.getUint8((y * image.width + x) * 4) < 240) {
          if (x < minX) minX = x;
          if (y < minY) minY = y;
        }
      }
    }
    expect(minX, greaterThan(image.width ~/ 2));
    expect(minY, greaterThan(image.height ~/ 2));
  });

  test('a fit plot keeps the window at the bottom of the sheet', () async {
    // The window is 20 x 2 mm on a 200 x 100 sheet, so fit doubles nothing in
    // y: the content occupies the bottom tenth of the page. Forgetting to undo
    // the fit scale before the page shift puts it at the top instead.
    final document = CadDocument();
    document.addLayout(
      const Layout(
        name: 'A3',
        blockName: '*Paper_Space',
        tabOrder: 1,
        paperWidth: 200,
        paperHeight: 100,
        plotWindow: Bounds2(0, 0, 20, 2),
        plotFit: true,
      ),
    );
    document.setActiveLayout('A3');
    document.addEntity(
      const LineEntity(id: 1, start: Vec2(0, 1), end: Vec2(20, 1)),
      blockName: '*Paper_Space',
    );
    final layout = document.activeLayout;

    final bytes = await renderPlotPng(
      document: document,
      frame: Plotter.frame(document, layout: layout),
      layers: const {'0'},
      longEdge: 128,
      layout: layout,
    );
    final codec = await ui.instantiateImageCodec(bytes);
    final image = (await codec.getNextFrame()).image;
    addTearDown(image.dispose);
    expect(image.width, 128);
    expect(image.height, 64);

    final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    var sumY = 0.0;
    var count = 0;
    for (var y = 0; y < image.height; y++) {
      for (var x = 0; x < image.width; x++) {
        if (data.getUint8((y * image.width + x) * 4) < 240) {
          sumY += y;
          count++;
        }
      }
    }
    expect(count, greaterThan(0));
    expect(sumY / count, greaterThan(32));
  });

  test('a png honours the plot offset the vector plot applies', () async {
    Future<double> inkCenterX({required double offsetX}) async {
      final document = CadDocument();
      document.addLayout(
        Layout(
          name: 'A3',
          blockName: '*Paper_Space',
          tabOrder: 1,
          paperWidth: 200,
          paperHeight: 100,
          plotOffsetX: offsetX,
          plotOffsetY: 0,
        ),
      );
      document.setActiveLayout('A3');
      document.addEntity(
        const LineEntity(id: 1, start: Vec2(10, 20), end: Vec2(40, 80)),
        blockName: '*Paper_Space',
      );
      final layout = document.activeLayout;
      final bytes = await renderPlotPng(
        document: document,
        frame: Plotter.frame(document, layout: layout),
        layers: const {'0'},
        longEdge: 128,
        layout: layout,
      );
      final codec = await ui.instantiateImageCodec(bytes);
      final image = (await codec.getNextFrame()).image;
      addTearDown(image.dispose);
      final data = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      var sum = 0.0;
      var count = 0;
      for (var y = 0; y < image.height; y++) {
        for (var x = 0; x < image.width; x++) {
          final i = (y * image.width + x) * 4;
          if (data.getUint8(i) < 240) {
            sum += x;
            count++;
          }
        }
      }
      expect(count, greaterThan(0));
      return sum / count;
    }

    final atOrigin = await inkCenterX(offsetX: 0);
    final shifted = await inkCenterX(offsetX: 60);
    // 60 mm on a 200 mm sheet is 30% of the page's 128 px width.
    expect(shifted, greaterThan(atOrigin + 25));
  });
}
