import 'dart:math' as math;
import 'dart:ui';

import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/testing.dart';
import 'package:fancad_test/fancad_test.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const size = Size(1000, 800);

  CadDocument paperWithModelLine() {
    final document = CadDocument();
    document.addEntity(
      LineEntity(id: 0, start: const Vec2(0, 0), end: const Vec2(80, 0)),
      blockName: document.modelSpaceBlockName,
    );
    document.addLayout(
      Layout(
        name: 'Layout1',
        blockName: '*Paper_Space',
        tabOrder: 1,
        viewports: const [
          PaperViewport(
            paperBounds: Bounds2(10, 10, 200, 150),
            modelCenter: Vec2(40, 0),
            scale: 1,
          ),
        ],
      ),
    );
    document.setActiveLayout('Layout1');
    return document;
  }

  test('picks a model-space line through a paper viewport', () {
    final document = paperWithModelLine();
    final view = CadViewport.fit(document.extents, size);
    // Midpoint of the line, mapped onto the sheet by the viewport.
    const onSheet = Vec2(105, 80);

    final hit = const Picker().pickTopmost(document, view, onSheet);

    expect(hit, isNotNull);
    expect(document.entity(hit!.entityId), isA<LineEntity>());
  });

  test('does not pick model geometry beside the viewport', () {
    final document = paperWithModelLine();
    final view = CadViewport.fit(document.extents, size);

    final hit = const Picker().pickTopmost(document, view, const Vec2(280, 80));

    expect(hit, isNull);
  });

  test('a crossing window over the viewport selects the model line', () {
    final document = paperWithModelLine();
    final view = CadViewport.fit(document.extents, size);

    final ids = const Picker().pickWindow(
      document,
      view,
      const Bounds2(90, 70, 120, 90),
      crossing: true,
    );

    expect(ids, isNotEmpty);
    expect(document.entity(ids.first), isA<LineEntity>());
  });

  test('maps model-space grips onto the paper viewport', () {
    final document = paperWithModelLine();
    final id = document.entities.first.id;
    final grips = const Picker().displayGrips(document, [id]);

    expect(grips, hasLength(3));
    expect(grips[0].paperPoint.x, closeTo(65, 1e-9));
    expect(grips[0].paperPoint.y, closeTo(80, 1e-9));
    expect(grips[2].paperPoint.x, closeTo(145, 1e-9));
    expect(grips[2].paperPoint.y, closeTo(80, 1e-9));
    expect(grips[0].viewport, isNotNull);
  });

  test('picks a model-space grip through a paper viewport', () {
    final document = paperWithModelLine();
    final view = CadViewport.fit(document.extents, size);
    final id = document.entities.first.id;

    final hit = const Picker().pickGripAmong(
      document,
      [id],
      view,
      const Vec2(65, 80),
    );

    expect(hit, isNotNull);
    expect(hit!.entityId, id);
    expect(hit.gripIndex, 0);
    final model = hit.viewport!.paperToModel()!.transform(const Vec2(65, 80));
    expect(model.x, closeTo(0, 1e-9));
    expect(model.y, closeTo(0, 1e-9));
  });

  test('does not pick a model grip beside the viewport', () {
    final document = paperWithModelLine();
    final view = CadViewport.fit(document.extents, size);
    final id = document.entities.first.id;

    final hit = const Picker().pickGripAmong(
      document,
      [id],
      view,
      const Vec2(0, 0),
    );

    expect(hit, isNull);
  });

  test('outlines a model-space line on the paper viewport', () {
    final document = paperWithModelLine();
    final id = document.entities.first.id;
    final sink = PolylineSink();

    Picker.emitInActiveLayout(document, [id], sink, tolerance: 0.1);

    expect(sink.polylines, isNotEmpty);
    final xy = sink.polylines.first;
    // Viewport centre (105, 80) looks at model (40, 0) at 1:1.
    expect(xy[0], closeTo(65, 1e-9));
    expect(xy[1], closeTo(80, 1e-9));
    expect(xy[2], closeTo(145, 1e-9));
    expect(xy[3], closeTo(80, 1e-9));
  });

  test('outlines a paper-space line in sheet coordinates', () {
    final document = paperWithModelLine();
    final paper = document.addEntity(
      const LineEntity(id: 0, start: Vec2(12, 14), end: Vec2(40, 14)),
      blockName: '*Paper_Space',
    );
    final sink = PolylineSink();

    Picker.emitInActiveLayout(document, [paper.id], sink, tolerance: 0.1);

    expect(sink.polylines, isNotEmpty);
    final xy = sink.polylines.first;
    expect(xy[0], closeTo(12, 1e-9));
    expect(xy[1], closeTo(14, 1e-9));
    expect(xy[2], closeTo(40, 1e-9));
    expect(xy[3], closeTo(14, 1e-9));
  });

  test('does not pick a layer frozen in the viewport', () {
    final document = paperWithModelLine();
    document.putLayer(const LayerDef(name: '0'));
    document.addLayout(
      document.activeLayout.copyWith(
        viewports: [
          document.activeLayout.viewports.single.copyWith(
            frozenLayers: const ['0'],
          ),
        ],
      ),
    );
    final view = CadViewport.fit(document.extents, size);

    expect(
      const Picker().pickTopmost(document, view, const Vec2(105, 80)),
      isNull,
    );
  });

  test('does not pick model geometry through an off viewport', () {
    final document = paperWithModelLine();
    document.addLayout(
      document.activeLayout.copyWith(
        viewports: [
          document.activeLayout.viewports.single.copyWith(isOn: false),
        ],
      ),
    );
    final view = CadViewport.fit(document.extents, size);

    expect(
      const Picker().pickTopmost(document, view, const Vec2(105, 80)),
      isNull,
    );
    expect(
      const Picker().pickViewportFrame(document, view, const Vec2(10, 80)),
      0,
    );
  });

  test('picks a paper viewport by its frame, not its interior', () {
    final document = paperWithModelLine();
    final view = CadViewport.fit(document.extents, size);

    expect(
      const Picker().pickViewportFrame(document, view, const Vec2(10, 80)),
      0,
    );
    expect(
      const Picker().pickViewportFrame(document, view, const Vec2(105, 80)),
      isNull,
    );
  });

  test('shows grips on a selected paper viewport', () {
    final document = paperWithModelLine();
    final grips = const Picker().displayViewportGrips(document, [0]);

    expect(grips, hasLength(9));
    expect(grips[0].isViewportFrame, isTrue);
    expect(grips[0].paperPoint, const Vec2(10, 10));
    expect(grips[8].paperPoint, const Vec2(105, 80));
  });

  test('a fill is picked inside; invisible geometry is skipped, a locked layer '
      'stays selectable', () {
    const view = CadViewport(
      center: Vec2(5, 5),
      scale: 1,
      size: Size(800, 600),
    );
    final document = CadDocument()
      ..putLayer(const LayerDef(name: 'LOCK', locked: true))
      ..addEntity(
        const SolidEntity(
          id: 0,
          corners: [Vec2(0, 0), Vec2(10, 0), Vec2(10, 10), Vec2(0, 10)],
        ),
      )
      ..addEntity(
        const LineEntity(
          id: 0,
          props: EntityProps(visible: false),
          start: Vec2(20, 0),
          end: Vec2(30, 0),
        ),
      )
      ..addEntity(
        const LineEntity(
          id: 0,
          props: EntityProps(layer: 'LOCK'),
          start: Vec2(40, 0),
          end: Vec2(50, 0),
        ),
      );

    final fill = const Picker().pickTopmost(document, view, const Vec2(5, 5));
    expect(fill, isNotNull);
    expect(document.entity(fill!.entityId), isA<SolidEntity>());

    expect(
      const Picker().pickTopmost(document, view, const Vec2(25, 0)),
      isNull,
    );
    final locked = const Picker().pickTopmost(
      document,
      view,
      const Vec2(45, 0),
    );
    expect(locked, isNotNull);
    expect(document.entity(locked!.entityId), isA<LineEntity>());
    expect(const Picker().displayGrips(document, [locked.entityId]), isEmpty);
    expect(
      const Picker().pickTopmost(
        document,
        view,
        const Vec2(5, 5),
        filter: (_) => false,
      ),
      isNull,
    );
  });

  test(
    'flatten length and model-space frame pick cannot invent a viewport',
    () {
      const view = CadViewport(
        center: Vec2(5, 5),
        scale: 1,
        size: Size(800, 600),
      );
      final document = CadDocument()
        ..addEntity(
          const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(10, 0)),
        );
      final id = document.entities.single.id;
      final sink = Picker.flatten(document, id, tolerance: 0.1);
      expect(Picker.lengthOf(sink), closeTo(10, 1e-9));

      expect(
        const Picker().pickViewportFrame(document, view, const Vec2(0, 0)),
        isNull,
      );
      expect(const Picker().displayViewportGrips(document, [0]), isEmpty);

      final grip = const Picker().pickGrip(
        document,
        document.entities.single,
        view,
        const Vec2.zero(),
      );
      expect(grip, 0);
    },
  );

  test('hover pick reuses tessellation without collapsing an insert', () {
    final document = CadDocument();
    document.addEntity(
      const CircleEntity(id: 1, center: Vec2.zero(), radius: 8),
      blockName: 'TICK',
    );
    document
      ..putBlock(const BlockRecord(name: 'TICK', entityIds: [1]))
      ..addEntity(
        const InsertEntity(id: 2, blockName: 'TICK', position: Vec2.zero()),
      );
    final cache = TessellationCache();
    const view = CadViewport(
      center: Vec2.zero(),
      scale: 0.1,
      size: Size(200, 200),
    );
    WorldSceneBuilder(
      palette: AciPalette.dark,
      cache: cache,
    ).build(document, view, detail: 1);
    cache.resetStatistics();

    final picker = Picker(cache: cache);
    expect(picker.pickTopmost(document, view, const Vec2.zero()), isNotNull);
    expect(cache.misses, greaterThan(0));
    final misses = cache.misses;
    cache.resetStatistics();
    expect(picker.pickTopmost(document, view, const Vec2.zero()), isNotNull);
    expect(cache.hits, greaterThan(0));
    expect(cache.misses, 0);
    expect(misses, greaterThan(0));
  });

  test('a rotated dimension is pickable on its moved *D stroke', () {
    final document = CadDocument();
    document.addEntity(
      const LineEntity(id: 1, start: Vec2.zero(), end: Vec2(10, 4)),
      blockName: r'*D1',
    );
    final dim = document
        .addEntity(
          const DimensionEntity(
            id: 2,
            blockName: r'*D1',
            definitionPoints: [Vec2.zero(), Vec2(10, 0), Vec2(5, 4)],
            textPosition: Vec2(5, 4),
            measurement: 10,
          ),
        )
        .id;
    document.indexFor(document.modelSpaceBlockName);

    Transaction(
      document,
    ).transform(dim, Mat3.rotationAbout(math.pi / 2, Vec2.zero()));

    const view = CadViewport(
      center: Vec2(-2, 5),
      scale: 10,
      size: Size(400, 400),
    );
    final hit = const Picker().pickTopmost(document, view, const Vec2(-2, 5));
    expect(hit, isNotNull);
    expect(hit!.entityId, dim);
  });
  test('a REGION is picked by clicking inside it', () {
    final document = CadDocument();
    document.addEntity(
      RegionEntity(
        id: 0,
        components: [
          RegionComponent(
            outer: RegionLoop(const [
              RegionLine(start: Vec2(0, 0), end: Vec2(100, 0)),
              RegionLine(start: Vec2(100, 0), end: Vec2(100, 100)),
              RegionLine(start: Vec2(100, 100), end: Vec2(0, 100)),
              RegionLine(start: Vec2(0, 100), end: Vec2(0, 0)),
            ]),
          ),
        ],
      ),
    );
    const view = CadViewport(center: Vec2(50, 50), scale: 1, size: size);
    final hit = const Picker().pickTopmost(document, view, const Vec2(50, 50));
    expect(hit, isNotNull);
    expect(document.entity(hit!.entityId), isA<RegionEntity>());
  });

  test('a stroked note picks anywhere inside its box', () {
    // Ink only covers the left fifth of each advance, so the gaps between
    // letters are real holes. The pick aperture is deliberately smaller.
    final font = ShxFont(
      header: 'AutoCAD-86 unifont 1.0',
      above: 1,
      glyphs: {
        65: const ShxGlyph(
          code: 65,
          name: 'A',
          advance: 1,
          commands: [
            ShxDraw(to: Vec2(0, 0), penDown: true),
            ShxDraw(to: Vec2(0.2, 1), penDown: true),
          ],
        ),
      },
    );
    final document = drawing(
      textStyles: const [TextStyleDef(name: 'CHINA', fontFamily: 'wide.shx')],
      entities: const [
        TextEntity(
          id: 1,
          position: Vec2(0, 0),
          content: 'AAA',
          height: 10,
          styleName: 'CHINA',
        ),
      ],
    );
    final view = CadViewport(center: const Vec2(15, 5), scale: 10, size: size);
    final picker = Picker(shxFonts: ShxFontTable({'wide': font}));

    // x=15 is three units from the nearest stroke and outside the aperture.
    final hit = picker.pickTopmost(document, view, const Vec2(15, 5));
    expect(hit, isNotNull);
    expect(hit!.entityId, 1);
    expect(document.entity(1), isA<TextEntity>());

    // The real face is wider than the font-independent document index.
    const tail = Vec2(20.8, 5);
    expect(document.boundsOfEntity(document.entity(1)!).maxX, lessThan(tail.x));
    expect(picker.pickTopmost(document, view, tail)?.entityId, 1);
    expect(picker.pickTopmost(document, view, const Vec2(24, 5)), isNull);

    document.addEntity(
      const TextEntity(
        id: 2,
        position: Vec2(100, 0),
        content: 'AAA',
        height: 10,
        styleName: 'CHINA',
      ),
    );
    expect(
      picker.pickTopmost(document, view, const Vec2(120.8, 5))?.entityId,
      2,
    );

    // A crossing window strictly inside the box touches no stroke, but it
    // still selects the note.
    final crossed = picker.pickWindow(
      document,
      view,
      const Bounds2(14, 3, 16, 4),
      crossing: true,
    );
    expect(crossed, [1]);
  });

  test('a fallback text run is pickable past its estimated bounds', () {
    final document = drawing(
      entities: const [
        MTextEntity(
          id: 1,
          position: Vec2.zero(),
          content: '霍桑三人沙发右背架组件详图',
          height: 20,
          attachment: 2,
        ),
      ],
    );
    final entity = document.entity(1)!;
    final sink = PolylineSink();
    entity.emit(document.emitContext(tolerance: 0.1), sink);
    final bounds = TextRunPainter(
      paragraphs: ParagraphCache(),
    ).modelBounds(sink.texts.single);
    final estimate = document.boundsOfEntity(entity);
    expect(bounds.maxX, greaterThan(estimate.maxX));
    final point = Vec2((bounds.maxX + estimate.maxX) / 2, bounds.center.y);
    final view = CadViewport(center: point, scale: 8, size: size);
    expect(const Picker().pickTopmost(document, view, point)?.entityId, 1);
    expect(
      const Picker().pickTopmost(
        document,
        view,
        Vec2(bounds.maxX + 8, point.y),
      ),
      isNull,
    );
  });

  test('a gap between the lines of a note still picks it', () {
    final font = ShxFont(
      header: 'AutoCAD-86 unifont 1.0',
      above: 1,
      glyphs: {
        65: const ShxGlyph(
          code: 65,
          name: 'A',
          advance: 1,
          commands: [
            ShxDraw(to: Vec2(0, 0), penDown: true),
            ShxDraw(to: Vec2(0.2, 1), penDown: true),
          ],
        ),
      },
    );
    final document = drawing(
      textStyles: const [TextStyleDef(name: 'CHINA', fontFamily: 'wide.shx')],
      entities: const [
        MTextEntity(
          id: 2,
          position: Vec2(0, 0),
          content: 'AAAA\\PA',
          height: 10,
          styleName: 'CHINA',
        ),
      ],
    );
    final view = CadViewport(
      center: const Vec2(15, -13),
      scale: 10,
      size: size,
    );
    final picker = Picker(shxFonts: ShxFontTable({'wide': font}));

    // Between the two rows: inside the note, far from either stroke.
    final hit = picker.pickTopmost(document, view, const Vec2(15, -13));
    expect(hit, isNotNull);
    expect(hit!.entityId, 2);
  });

  test('binding faces drops a flatten made with the old table', () {
    final font = ShxFont(
      header: 'AutoCAD-86 unifont 1.0',
      above: 1,
      glyphs: {
        65: const ShxGlyph(
          code: 65,
          name: 'A',
          advance: 1,
          commands: [ShxDraw(to: Vec2(0.4, 1), penDown: true)],
        ),
      },
    );
    final table = ShxFontTable({'wide': font});
    final document = drawing(
      textStyles: const [TextStyleDef(name: 'CHINA', fontFamily: 'wide.shx')],
      entities: const [
        TextEntity(
          id: 1,
          position: Vec2(0, 0),
          content: 'AAAAAAAAAA',
          height: 10,
          styleName: 'CHINA',
        ),
      ],
    );
    final view = CadViewport(center: const Vec2(50, 5), scale: 10, size: size);

    final renderer = CanvasRenderer();
    addTearDown(renderer.dispose);
    // Before the canvas binds the faces, a pick flattens the note as TTF
    // text and keeps it in the shared cache.
    final stale = renderer.picker;
    expect(stale.shxFonts.isEmpty, isTrue);
    stale.pickTopmost(document, view, const Vec2(50, 5));
    expect(renderer.tessellation.entryCount, greaterThan(0));

    renderer.bindAppearance(palette: AciPalette.dark, shxFonts: table);
    expect(renderer.tessellation.entryCount, 0);

    // The current picker re-flattens with the note's real face.
    final sink = PolylineSink();
    Picker.emitInActiveLayout(
      document,
      const [1],
      sink,
      tolerance: view.tolerance,
      cache: renderer.tessellation,
      shxFonts: renderer.picker.shxFonts,
    );
    expect(sink.texts, isEmpty);
    expect(sink.polylines, isNotEmpty);
  });
}
