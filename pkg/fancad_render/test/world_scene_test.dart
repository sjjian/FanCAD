import 'dart:ui' as ui;

import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a world scene keeps geometry far outside the reference camera', () {
    final document = CadDocument()
      ..addEntity(const LineEntity(id: 1, start: Vec2.zero(), end: Vec2(10, 0)))
      ..addEntity(
        const LineEntity(id: 2, start: Vec2(10000, 0), end: Vec2(10010, 0)),
      )
      ..addEntity(
        const LineEntity(id: 3, start: Vec2(20000, 0), end: Vec2(20010, 0)),
      );
    const reference = CadViewport(
      center: Vec2.zero(),
      scale: 10,
      size: ui.Size(100, 100),
    );
    final scene = WorldSceneBuilder(
      palette: AciPalette.dark,
    ).build(document, reference);

    expect(scene, isNotNull);
    expect(scene!.segmentCount, 3);
    expect(scene.lineBatches, isNotEmpty);
    // The reference camera sees only the first line; the retained scene still
    // holds the other two so zooming out never reveals an empty border.
    expect(scene.bounds.width, greaterThan(20000));
  });

  test('a plot paint aligns and removes overlapping linework', () {
    final document = CadDocument()
      ..addEntity(const LineEntity(id: 1, start: Vec2.zero(), end: Vec2(10, 0)))
      ..addEntity(
        const LineEntity(id: 2, start: Vec2.zero(), end: Vec2(10, 0)),
      );
    const reference = CadViewport(
      center: Vec2(5, 0),
      scale: 10,
      size: ui.Size(100, 100),
    );
    final scene = WorldSceneBuilder(
      palette: AciPalette.dark,
    ).build(document, reference, detail: 1)!;
    final painter = WorldScenePainter(paragraphs: ParagraphCache());
    addTearDown(painter.dispose);

    final plainRecorder = ui.PictureRecorder();
    painter.paint(ui.Canvas(plainRecorder), scene, reference);
    plainRecorder.endRecording().dispose();
    expect(painter.lastDrawnSegments, 2);

    final plotRecorder = ui.PictureRecorder();
    painter.paint(
      ui.Canvas(plotRecorder),
      scene,
      reference,
      alignToPixels: true,
    );
    plotRecorder.endRecording().dispose();
    expect(painter.lastDrawnSegments, 1);
  });

  test('a plot build walks only the frame it was given', () {
    final document = CadDocument()
      ..addEntity(const LineEntity(id: 1, start: Vec2.zero(), end: Vec2(10, 0)))
      ..addEntity(
        const LineEntity(id: 2, start: Vec2(10000, 0), end: Vec2(10010, 0)),
      );
    const reference = CadViewport(
      center: Vec2(5, 0),
      scale: 10,
      size: ui.Size(100, 100),
    );
    final scene = WorldSceneBuilder(palette: AciPalette.dark).build(
      document,
      reference,
      detail: 1,
      buildBounds: const Bounds2(-10, -10, 20, 10),
    );

    expect(scene, isNotNull);
    expect(scene!.entityCount, 1);
    expect(scene.segmentCount, 1);
  });

  test('a fill crossing the build frame survives for the vector writer', () {
    final document = CadDocument()
      ..addEntity(
        const SolidEntity(
          id: 1,
          corners: [
            Vec2(-100, -100),
            Vec2(100, -100),
            Vec2(100, 100),
            Vec2(-100, 100),
          ],
        ),
      );
    const reference = CadViewport(
      center: Vec2(5, 5),
      scale: 1,
      size: ui.Size(100, 100),
    );

    final vector =
        WorldSceneBuilder(
          palette: AciPalette.light,
          mode: SceneMode.vector,
        ).build(
          document,
          reference,
          detail: 1,
          buildBounds: const Bounds2(0, 0, 10, 10),
        )!;
    expect(vector.fillBatches, isNotEmpty);
    expect(vector.fillBatches.first.rings, isNotEmpty);

    final live = WorldSceneBuilder(
      palette: AciPalette.light,
    ).build(document, reference, detail: 1)!;
    expect(live.fillBatches, isNotEmpty);
    expect(live.fillBatches.first.rings, isEmpty);
  });

  test('a paper layout falls back to its sheet when no window is given', () {
    final document = CadDocument();
    document.addLayout(
      const Layout(
        name: 'A3',
        blockName: '*Paper_Space',
        tabOrder: 1,
        paperWidth: 420,
        paperHeight: 297,
      ),
    );
    document.addEntity(
      const LineEntity(id: 1, start: Vec2(10, 10), end: Vec2(100, 10)),
      blockName: '*Paper_Space',
    );

    final scene = WorldSceneBuilder(palette: AciPalette.dark).build(
      document,
      const CadViewport(
        center: Vec2(210, 148.5),
        scale: 1,
        size: ui.Size(420, 297),
      ),
      detail: 1,
      layout: document.layouts.last,
    );

    expect(scene, isNotNull);
    expect(scene!.entityCount, 1);
  });

  test('a slice job keeps the document version it started from', () {
    final document = CadDocument()
      ..addEntity(
        const LineEntity(id: 1, start: Vec2.zero(), end: Vec2(10, 0)),
      );
    const reference = CadViewport(
      center: Vec2.zero(),
      scale: 10,
      size: ui.Size(100, 100),
    );
    final job = WorldSceneBuilder(
      palette: AciPalette.dark,
    ).begin(document, reference)!;
    final started = document.version;

    document.addEntity(
      const LineEntity(id: 2, start: Vec2(0, 5), end: Vec2(10, 5)),
    );

    // The job still holds the entities it was handed at [started]. Comparing
    // [CadDocument.version] with itself later would always match, so the job
    // has to pin the number.
    expect(job.version, started);
    expect(job.version, isNot(document.version));
  });

  test('a world scene paints under a zoomed-out camera', () {
    final document = CadDocument()
      ..addEntity(const LineEntity(id: 1, start: Vec2.zero(), end: Vec2(10, 0)))
      ..addEntity(
        const LineEntity(id: 2, start: Vec2(10000, 0), end: Vec2(10010, 0)),
      );
    const reference = CadViewport(
      center: Vec2.zero(),
      scale: 10,
      size: ui.Size(100, 100),
    );
    final scene = WorldSceneBuilder(
      palette: AciPalette.dark,
    ).build(document, reference)!;
    final painter = WorldScenePainter(paragraphs: ParagraphCache());
    const zoomedOut = CadViewport(
      center: Vec2(5000, 0),
      scale: 0.01,
      size: ui.Size(800, 600),
    );
    final recorder = ui.PictureRecorder();
    painter.paint(ui.Canvas(recorder), scene, zoomedOut);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(800, 600);
    expect(image.width, 800);
    image.dispose();
    picture.dispose();
  });

  test('a world scene carries text through to the painter', () {
    final document = CadDocument()
      ..addEntity(
        const TextEntity(
          id: 1,
          position: Vec2.zero(),
          content: 'NOTE',
          height: 5,
        ),
      );
    const reference = CadViewport(
      center: Vec2.zero(),
      scale: 1,
      size: ui.Size(200, 200),
    );
    final scene = WorldSceneBuilder(
      palette: AciPalette.dark,
    ).build(document, reference)!;
    expect(scene.texts, hasLength(1));
    final painter = WorldScenePainter(paragraphs: ParagraphCache());
    final recorder = ui.PictureRecorder();
    painter.paint(ui.Canvas(recorder), scene, reference);
    recorder.endRecording().dispose();
  });

  test('an exact plot bypasses the text atlas', () {
    final document = CadDocument()
      ..addEntity(
        const TextEntity(
          id: 1,
          position: Vec2.zero(),
          content: 'NOTE',
          height: 5,
        ),
      );
    const reference = CadViewport(
      center: Vec2.zero(),
      scale: 1,
      size: ui.Size(200, 200),
    );
    final scene = WorldSceneBuilder(
      palette: AciPalette.dark,
    ).build(document, reference)!;
    final painter = WorldScenePainter(paragraphs: ParagraphCache());
    addTearDown(painter.dispose);
    final recorder = ui.PictureRecorder();
    painter.paint(
      ui.Canvas(recorder),
      scene,
      reference,
      textPixels: 0,
      maxTextDraws: 1 << 30,
      alignToPixels: true,
      exactText: true,
    );
    recorder.endRecording().dispose();

    expect(painter.textAtlas.length, 0);
  });

  test('a zoom paints the retained list without rebuilding it', () async {
    final document = CadDocument()
      ..addEntity(const LineEntity(id: 1, start: Vec2.zero(), end: Vec2(10, 0)))
      ..addEntity(
        const LineEntity(id: 2, start: Vec2(1000, 0), end: Vec2(1010, 0)),
      );
    final renderer = CanvasRenderer()..bindAppearance(palette: AciPalette.dark);
    addTearDown(renderer.dispose);
    var viewport = const CadViewport(
      center: Vec2(5, 0),
      scale: 10,
      size: ui.Size(200, 100),
    );
    ui.Image render() {
      final recorder = ui.PictureRecorder();
      renderer.render(
        ui.Canvas(recorder),
        RenderTarget(document: document, viewport: viewport),
      );
      final picture = recorder.endRecording();
      final image = picture.toImageSync(200, 100);
      picture.dispose();
      return image;
    }

    render().dispose();
    expect(renderer.diagnostics.builds, 1);

    // Zoom out so both the near and far line are visible without a rebuild:
    // the list covers the whole layout, and the painter applies the new
    // camera to it.
    viewport = const CadViewport(
      center: Vec2(500, 0),
      scale: 0.1,
      size: ui.Size(200, 100),
    );
    final image = render();
    expect(
      renderer.diagnostics.builds,
      1,
      reason: 'a zoom frame must not rebuild the list',
    );

    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    expect(bytes, isNotNull);
    // The far line lands near x=150. It was outside the first camera's view,
    // so a painted pixel proves the retained list is what the zoom shows.
    var farInk = 0;
    for (var x = 148; x <= 152; x++) {
      for (var y = 48; y <= 52; y++) {
        final alpha = bytes!.getUint8((y * 200 + x) * 4 + 3);
        if (alpha > 0) farInk++;
      }
    }
    expect(farInk, greaterThan(0));
    image.dispose();
  });

  test('the retained scene is flattened finer than the reference camera', () {
    // A point-per-object overview is only meant to be seen from far away. If
    // the preview detail is not several times finer than the reference camera,
    // zooming in leaves every small object as the dot it was collapsed to.
    expect(WorldSceneBuilder.previewDetail, greaterThan(1));

    final document = CadDocument()
      ..addEntity(
        const LineEntity(id: 1, start: Vec2.zero(), end: Vec2(0.5, 0)),
      );
    const reference = CadViewport(
      center: Vec2(0.25, 0),
      scale: 1,
      size: ui.Size(100, 100),
    );
    final scene = WorldSceneBuilder(
      palette: AciPalette.dark,
    ).build(document, reference)!;
    expect(scene.segmentCount, 1);
  });

  test('the retained scene wraps MTEXT like the projected scene', () {
    // A wrapped note breaks its lines where the measured advance says it
    // should. If the retained builder fell back to the rough per-character
    // estimate instead, the same note would lay out differently on screen
    // than in a plot or PNG export.
    final document = CadDocument()
      ..addEntity(
        const MTextEntity(
          id: 1,
          position: Vec2.zero(),
          content: r'挡片 BC1364  16*3*20\P(注意铁片焊接位置,只焊三面)',
          height: 16.8,
          rectangleWidth: 70,
        ),
      );
    const viewport = CadViewport(
      center: Vec2(35, -60),
      scale: 1,
      size: ui.Size(400, 300),
    );

    final retained = WorldSceneBuilder(
      palette: AciPalette.dark,
    ).build(document, viewport, detail: WorldSceneBuilder.previewDetail)!;
    final projected = WorldSceneBuilder(
      palette: AciPalette.dark,
    ).build(document, viewport, detail: 1)!;

    final retainedRuns = [
      for (final item in retained.texts) item.geometry.text,
    ];
    final projectedRuns = [
      for (final item in projected.texts) item.geometry.text,
    ];
    expect(retainedRuns.length, greaterThan(1));
    expect(retainedRuns, projectedRuns);
  });

  test(
    'a model fill through a paper viewport is cut at the window edge',
    () async {
      // Model geometry seen through a viewport belongs to the sheet only inside
      // the window. Lines are cut when the scene is built; a fill cannot be cut
      // that way without changing its shape, so the painter has to honour the
      // clip the scene carries.
      final document = CadDocument();
      document.addLayout(
        const Layout(
          name: 'A3',
          blockName: '*Paper_Space',
          tabOrder: 1,
          paperWidth: 420,
          paperHeight: 297,
          viewports: [
            PaperViewport(
              paperBounds: Bounds2(20, 20, 120, 120),
              modelCenter: Vec2.zero(),
              scale: 1,
            ),
          ],
        ),
      );
      document.setActiveLayout('A3');
      document.addEntity(
        const SolidEntity(
          id: 1,
          corners: [
            Vec2(-200, -200),
            Vec2(200, -200),
            Vec2(200, 200),
            Vec2(-200, 200),
          ],
        ),
        blockName: document.modelSpaceBlockName,
      );

      const viewport = CadViewport(
        center: Vec2(210, 148.5),
        scale: 1,
        size: ui.Size(420, 297),
      );
      final scene = WorldSceneBuilder(
        palette: AciPalette.light,
      ).build(document, viewport, layout: document.activeLayout);
      expect(scene, isNotNull);
      final painter = WorldScenePainter(paragraphs: ParagraphCache());
      addTearDown(painter.dispose);
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder)
        ..drawRect(
          const ui.Rect.fromLTWH(0, 0, 420, 297),
          ui.Paint()..color = const ui.Color(0xFFFFFFFF),
        );
      painter.paint(canvas, scene!, viewport);
      final picture = recorder.endRecording();
      final image = picture.toImageSync(420, 297);
      picture.dispose();
      addTearDown(image.dispose);

      final bytes = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      int brightness(Vec2 paper) {
        final screen = viewport.toScreen(paper);
        final x = screen.dx.floor().clamp(0, 419);
        final y = screen.dy.floor().clamp(0, 296);
        return bytes.getUint8((y * 420 + x) * 4);
      }

      // Paper (70, 70) maps to model (20, 20): inside the window, inside the
      // solid.
      expect(brightness(const Vec2(70, 70)), lessThan(128));
      // Paper (150, 70) is beside the window but still inside the solid in model
      // space, so only the clip keeps the sheet white here.
      expect(brightness(const Vec2(150, 70)), greaterThan(240));
    },
  );

  test('an image frame is painted at its drawing coordinates', () async {
    // Image geometry is stored in drawing coordinates while every other batch
    // is local to the scene origin. Painting it through the same transform
    // would shift it by the origin.
    final document = CadDocument()
      ..addEntity(
        const ImageEntity(
          id: 1,
          reference: 'photo',
          origin: Vec2(1000, 1000),
          uVector: Vec2(100, 0),
          vVector: Vec2(0, 100),
        ),
      );
    const viewport = CadViewport(
      center: Vec2(1050, 1050),
      scale: 1,
      size: ui.Size(200, 200),
    );
    final scene = WorldSceneBuilder(
      palette: AciPalette.dark,
    ).build(document, viewport, detail: 1);
    expect(scene, isNotNull);
    expect(scene!.images, hasLength(1));
    expect(scene.origin.x, closeTo(1050, 1e-9));

    final painter = WorldScenePainter(paragraphs: ParagraphCache());
    addTearDown(painter.dispose);
    final recorder = ui.PictureRecorder();
    painter.paint(
      ui.Canvas(recorder)
        ..drawColor(const ui.Color(0xFF000000), ui.BlendMode.src),
      scene,
      viewport,
    );
    final picture = recorder.endRecording();
    final image = picture.toImageSync(200, 200);
    picture.dispose();
    addTearDown(image.dispose);

    final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    // The left edge of the frame is at drawing x = 1000, y = 1050.
    final onEdge = viewport.toScreen(const Vec2(1000, 1050));
    final x = onEdge.dx.floor().clamp(0, 199);
    final y = onEdge.dy.floor().clamp(0, 199);
    expect(bytes.getUint8((y * 200 + x) * 4), greaterThan(40));
    // Doubling the origin would put the frame far outside this camera.
    expect(viewport.visibleBounds.containsPoint(2050, 2050), isFalse);
  });

  test('a pass keeps the order primitives were first emitted', () {
    final solid = SolidEntity(
      id: 1,
      corners: const [Vec2(0, 0), Vec2(10, 0), Vec2(10, 10), Vec2(0, 10)],
    );
    const line = LineEntity(id: 2, start: Vec2(0, 5), end: Vec2(10, 5));
    const reference = CadViewport(
      center: Vec2(5, 5),
      scale: 10,
      size: ui.Size(200, 200),
    );

    CadDocument build({required bool solidFirst}) {
      final document = CadDocument();
      if (solidFirst) {
        document.addEntity(solid);
        document.addEntity(line);
      } else {
        document.addEntity(line);
        document.addEntity(solid);
      }
      return document;
    }

    final fillFirst = WorldSceneBuilder(
      palette: AciPalette.light,
    ).build(build(solidFirst: true), reference, detail: 1)!;
    expect(fillFirst.passes, hasLength(1));
    expect(fillFirst.passes.single.items.first, isA<WorldFillBatch>());
    expect(fillFirst.passes.single.items.last, isA<WorldLineBatch>());

    final lineFirst = WorldSceneBuilder(
      palette: AciPalette.light,
    ).build(build(solidFirst: false), reference, detail: 1)!;
    expect(lineFirst.passes.single.items.first, isA<WorldLineBatch>());
    expect(lineFirst.passes.single.items.last, isA<WorldFillBatch>());
  });

  test(
    'a quick-text box is clipped in logical pixels on a 2x display',
    () async {
      // The glyph path works in physical pixels; the quick-text box path works
      // in logical pixels. Clipping one with the other's rectangle drops the box
      // entirely on a Retina display.
      final document = CadDocument();
      document.addLayout(
        const Layout(
          name: 'A3',
          blockName: '*Paper_Space',
          tabOrder: 1,
          paperWidth: 420,
          paperHeight: 297,
          viewports: [
            PaperViewport(
              paperBounds: Bounds2(20, 20, 120, 120),
              modelCenter: Vec2.zero(),
              scale: 1,
            ),
          ],
        ),
      );
      document.setActiveLayout('A3');
      document.addEntity(
        TextEntity(
          id: 1,
          position: const Vec2(35, -5),
          content: 'M' * 60,
          height: 0.9,
        ),
        blockName: document.modelSpaceBlockName,
      );

      const viewport = CadViewport(
        center: Vec2(210, 148.5),
        scale: 1,
        size: ui.Size(420, 297),
        devicePixelRatio: 2,
      );
      final scene = WorldSceneBuilder(
        palette: AciPalette.light,
      ).build(document, viewport, layout: document.activeLayout);
      expect(scene, isNotNull);
      expect(scene!.texts.single.clip, isNotNull);

      final painter = WorldScenePainter(paragraphs: ParagraphCache());
      addTearDown(painter.dispose);
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder)
        ..drawRect(
          const ui.Rect.fromLTWH(0, 0, 420, 297),
          ui.Paint()..color = const ui.Color(0xFFFFFFFF),
        );
      painter.paint(canvas, scene, viewport);
      final picture = recorder.endRecording();
      final image = picture.toImageSync(420, 297);
      picture.dispose();
      addTearDown(image.dispose);

      final bytes = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      int brightness(Vec2 paper) {
        final screen = viewport.toScreen(paper);
        final x = screen.dx.floor().clamp(0, 419);
        final y = screen.dy.floor().clamp(0, 296);
        return bytes.getUint8((y * 420 + x) * 4);
      }

      // The note starts at paper x = 105 and crosses the window edge at 120.
      expect(brightness(const Vec2(112, 65.4)), lessThan(240));
      expect(brightness(const Vec2(125, 65.4)), greaterThan(240));
    },
  );

  test('a window build emits entities in block draw order', () {
    final document = CadDocument()
      ..addEntity(const LineEntity(id: 1, start: Vec2(0, 0), end: Vec2(10, 0)))
      ..addEntity(
        const LineEntity(id: 2, start: Vec2(100, 0), end: Vec2(110, 0)),
      )
      ..addEntity(
        const LineEntity(id: 3, start: Vec2(200, 0), end: Vec2(210, 0)),
      );
    // An imported SORTENTSTABLE folded into the block list: 3, 1, 2.
    final block = document.blocks[document.modelSpaceBlockName]!;
    document.putBlock(block.copyWith(entityIds: [3, 1, 2]));
    const reference = CadViewport(
      center: Vec2(100, 0),
      scale: 1,
      size: ui.Size(400, 100),
    );

    final scene = WorldSceneBuilder(palette: AciPalette.light).build(
      document,
      reference,
      detail: 1,
      buildBounds: const Bounds2(-10, -10, 210, 10),
    )!;

    // The spatial index answers a window query in cell order; the build has
    // to put it back into block order before batching.
    final segments = scene.lineBatches.single.solid.view;
    expect(segments[0], closeTo(100, 1e-9));
    expect(segments[4], closeTo(-100, 1e-9));
    expect(segments[8], closeTo(0, 1e-9));
  });

  test('an explicit drawing order puts primitives in separate passes', () {
    final document = CadDocument()
      ..addEntity(
        const SolidEntity(
          id: 1,
          corners: [Vec2(0, 0), Vec2(10, 0), Vec2(10, 10), Vec2(0, 10)],
        ),
      )
      ..addEntity(const LineEntity(id: 2, start: Vec2(0, 5), end: Vec2(10, 5)));
    const reference = CadViewport(
      center: Vec2(5, 5),
      scale: 10,
      size: ui.Size(200, 200),
    );

    final scene = WorldSceneBuilder(
      palette: AciPalette.light,
      drawOrder: const {1: 5, 2: 1},
    ).build(document, reference, detail: 1)!;

    expect(scene.passes, hasLength(2));
    expect(scene.passes[0].order, 1);
    expect(scene.passes[0].items.single, isA<WorldLineBatch>());
    expect(scene.passes[1].order, 5);
    expect(scene.passes[1].items.single, isA<WorldFillBatch>());
  });
}
