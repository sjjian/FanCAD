import 'dart:ui' as ui;

import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  CadDocument drawing() {
    final document = CadDocument();
    for (var i = 0; i < 200; i++) {
      final x = (i % 20) * 10.0;
      final y = (i ~/ 20) * 10.0;
      document.addEntity(
        LineEntity(id: i + 1, start: Vec2(x, y), end: Vec2(x + 8, y + 8)),
      );
    }
    return document;
  }

  void render(CanvasRenderer renderer, CadDocument document, CadViewport view) {
    final recorder = ui.PictureRecorder();
    renderer.render(
      ui.Canvas(recorder),
      RenderTarget(document: document, viewport: view),
    );
    recorder.endRecording().dispose();
  }

  test('a deep zoom keeps painting the retained list', () async {
    final document = drawing();
    final renderer = CanvasRenderer()..bindAppearance(palette: AciPalette.dark);
    addTearDown(renderer.dispose);
    const overview = CadViewport(
      center: Vec2(95, 45),
      scale: 1,
      size: ui.Size(400, 200),
    );
    render(renderer, document, overview);
    expect(renderer.diagnostics.retained, isTrue);
    expect(renderer.diagnostics.builds, 1);

    // Sixteen times the detail the list was flattened at. There is no second
    // pipeline to hand this to: the list keeps painting, and the rebuild that
    // restores the curves starts once the camera settles.
    render(
      renderer,
      document,
      const CadViewport(
        center: Vec2(95, 45),
        scale: 16,
        size: ui.Size(400, 200),
      ),
    );
    expect(renderer.diagnostics.retained, isTrue);
    expect(
      renderer.diagnostics.builds,
      1,
      reason: 'a zoom in flight must not rebuild',
    );

    await Future<void>.delayed(CanvasRenderer.settleDelay * 2);
    for (var i = 0; i < 20; i++) {
      render(
        renderer,
        document,
        const CadViewport(
          center: Vec2(95, 45),
          scale: 16,
          size: ui.Size(400, 200),
        ),
      );
    }
    expect(renderer.diagnostics.builds, greaterThan(1));
    expect(renderer.diagnostics.retained, isTrue);
    expect(renderer.diagnostics.entityCount, greaterThan(0));
  });

  test('an edit keeps the retained list painting while it rebuilds', () {
    final document = drawing();
    final renderer = CanvasRenderer()..bindAppearance(palette: AciPalette.dark);
    addTearDown(renderer.dispose);
    const view = CadViewport(
      center: Vec2(95, 45),
      scale: 1,
      size: ui.Size(400, 200),
    );
    render(renderer, document, view);
    expect(renderer.diagnostics.retained, isTrue);

    final before = document.entity(1)!;
    document.replaceEntity(before.transformed(Mat3.translation(5, 5)));
    renderer.tessellation.invalidate([1]);
    renderer.invalidate();
    final beforeRebuild = renderer.diagnostics.builds;
    render(renderer, document, view);

    // The frame right after the change still paints the retained list: no
    // blank canvas, and nothing is handed to another rasteriser. The rebuild
    // starts on the same frame and lands a few frames later.
    expect(renderer.diagnostics.retained, isTrue);
    for (var i = 0; i < 40; i++) {
      render(renderer, document, view);
    }
    expect(renderer.diagnostics.builds, greaterThan(beforeRebuild));
    expect(renderer.diagnostics.retained, isTrue);
  });

  test('a paper layout is flattened into the same retained list', () async {
    final document = CadDocument();
    document.addEntity(
      const LineEntity(id: 1, start: Vec2(0, 0), end: Vec2(80, 0)),
      blockName: document.modelSpaceBlockName,
    );
    document.addLayout(
      const Layout(
        name: 'Layout1',
        blockName: '*Paper_Space',
        tabOrder: 1,
        paperWidth: 420,
        paperHeight: 297,
        viewports: [
          PaperViewport(
            paperBounds: Bounds2(10, 10, 200, 150),
            modelCenter: Vec2(40, 0),
            scale: 1,
          ),
        ],
      ),
    );
    document.setActiveLayout('Layout1');

    final renderer = CanvasRenderer()..bindAppearance(palette: AciPalette.dark);
    addTearDown(renderer.dispose);
    final view = CadViewport.fit(
      document.extents,
      const ui.Size(420, 297),
      margin: 0,
      devicePixelRatio: 1,
    );
    render(renderer, document, view);

    expect(renderer.diagnostics.retained, isTrue);
    expect(renderer.diagnostics.segmentCount, greaterThan(0));

    final recorder = ui.PictureRecorder();
    renderer.render(
      ui.Canvas(recorder),
      RenderTarget(document: document, viewport: view),
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(420, 297);
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    var ink = 0;
    for (var i = 3; i < bytes.lengthInBytes; i += 4) {
      if (bytes.getUint8(i) != 0) ink++;
    }
    expect(ink, greaterThan(0));
    image.dispose();
    picture.dispose();
  });
}
