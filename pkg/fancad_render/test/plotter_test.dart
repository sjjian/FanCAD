import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('an empty drawing still produces a well-formed SVG sheet', () {
    final svg = const Plotter().toSvg(CadDocument());
    expect(svg, startsWith('<?xml'));
    expect(svg, contains('<svg'));
    expect(svg, contains('</svg>'));
    expect(svg, contains('297'));
  });

  test('a model-space plot skips hidden entities', () {
    final document = CadDocument()
      ..addEntity(
        const LineEntity(
          id: 0,
          props: EntityProps(visible: false),
          start: Vec2.zero(),
          end: Vec2(8, 0),
        ),
      )
      ..addEntity(const PointEntity(id: 0, position: Vec2(2, 2)));
    final svg = const Plotter().toSvg(document);
    expect(svg, contains('<circle'));
    expect(svg, isNot(contains('M 0.0 0.0')));
  });

  test('an allow-list draws only those layers', () {
    final document = CadDocument()
      ..putLayer(const LayerDef(name: 'A'))
      ..putLayer(const LayerDef(name: 'B', plottable: false))
      ..addEntity(
        const LineEntity(
          id: 0,
          props: EntityProps(layer: 'A'),
          start: Vec2.zero(),
          end: Vec2(8, 0),
        ),
      )
      ..addEntity(
        const LineEntity(
          id: 0,
          props: EntityProps(layer: 'B'),
          start: Vec2(0, 40),
          end: Vec2(8, 40),
        ),
      );
    final kept = const Plotter().toSvg(document, layers: {'B'});
    expect('<path'.allMatches(kept).length, 1);
    expect(kept, contains('d="M 0.0 -40.0 L 8.0 -40.0"'));
    final dropped = const Plotter().toSvg(document, layers: {'A'});
    expect('<path'.allMatches(dropped).length, 1);
    expect(dropped, contains('d="M 0.0 -0.0 L 8.0 -0.0"'));
    expect(dropped, isNot(contains('d="M 0.0 -40.0')));
  });

  test('a one-shot window frames the plot', () {
    final document = CadDocument()
      ..addEntity(
        const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(100, 0)),
      );
    final framed = Plotter.frame(document, window: const Bounds2(0, 0, 10, 10));
    expect(framed.width, greaterThan(10));
    expect(framed.width, lessThan(20));
  });

  test('a non-plottable layer is omitted from SVG', () {
    final document = CadDocument()
      ..putLayer(const LayerDef(name: 'VIEWPORT-FRAME', plottable: false))
      ..addEntity(
        const LineEntity(
          id: 0,
          props: EntityProps(layer: 'VIEWPORT-FRAME'),
          start: Vec2.zero(),
          end: Vec2(8, 0),
        ),
      );
    final svg = const Plotter().toSvg(document);
    expect(svg, isNot(contains('<path')));
  });

  test('a paper-space plot skips a hidden layer', () {
    final document = CadDocument()
      ..putLayer(const LayerDef(name: 'NOTES', visible: false));
    document.addLayout(
      const Layout(name: 'A3', blockName: '*Paper_Space', tabOrder: 1),
    );
    document.addEntity(
      const LineEntity(
        id: 0,
        props: EntityProps(layer: 'NOTES'),
        start: Vec2(10, 10),
        end: Vec2(80, 10),
      ),
      blockName: '*Paper_Space',
    );
    final svg = const Plotter().toSvg(document, layout: document.layouts.last);
    expect(svg, isNot(contains('<path')));
  });

  test('a viewport plot skips hidden model entities', () {
    final document = CadDocument()
      ..addEntity(
        const LineEntity(
          id: 0,
          props: EntityProps(visible: false),
          start: Vec2.zero(),
          end: Vec2(8, 0),
        ),
      );
    document.addLayout(
      const Layout(
        name: 'A3',
        blockName: '*Paper_Space',
        tabOrder: 1,
        viewports: [
          PaperViewport(
            paperBounds: Bounds2(10, 10, 100, 80),
            modelCenter: Vec2(4, 0),
          ),
        ],
      ),
    );
    final svg = const Plotter().toSvg(document, layout: document.layouts.last);
    expect(svg, isNot(contains('M 0.0 0.0')));
  });

  test('a viewport plot omits layers frozen in that window', () {
    final document = CadDocument()..putLayer(const LayerDef(name: 'DIM'));
    document.addEntity(
      const LineEntity(
        id: 0,
        props: EntityProps(layer: 'DIM'),
        start: Vec2(0, 4),
        end: Vec2(8, 4),
      ),
    );
    const viewport = PaperViewport(
      paperBounds: Bounds2(10, 10, 100, 80),
      modelCenter: Vec2(4, 2),
    );
    document.addLayout(
      const Layout(
        name: 'A3',
        blockName: '*Paper_Space',
        tabOrder: 1,
        viewports: [viewport],
      ),
    );
    final shown = const Plotter().toSvg(
      document,
      layout: document.layouts.last,
    );
    expect(shown, contains('<path'));

    document.addLayout(
      const Layout(
        name: 'A3',
        blockName: '*Paper_Space',
        tabOrder: 1,
        viewports: [
          PaperViewport(
            paperBounds: Bounds2(10, 10, 100, 80),
            modelCenter: Vec2(4, 2),
            frozenLayers: ['DIM'],
          ),
        ],
      ),
    );
    final hidden = const Plotter().toSvg(
      document,
      layout: document.layouts.last,
    );
    expect(hidden, isNot(contains('<path')));
    expect(document.activeLayoutName, 'Model');
  });

  test('an off viewport is not clipped or framed', () {
    final document = CadDocument();
    document.addEntity(
      const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(10, 0)),
    );
    document.addLayout(
      const Layout(
        name: 'A3',
        blockName: '*Paper_Space',
        tabOrder: 1,
        viewports: [
          PaperViewport(
            paperBounds: Bounds2(10, 10, 100, 80),
            modelCenter: Vec2.zero(),
            isOn: false,
          ),
        ],
      ),
    );

    final svg = const Plotter().toSvg(document, layout: document.layouts.last);
    expect(svg, isNot(contains('clipPath')));
    expect(svg, isNot(contains('clip-path')));
  });

  test('text escapes markup in SVG', () {
    final document = CadDocument()
      ..addEntity(
        const TextEntity(id: 0, position: Vec2(1, 2), content: 'Hi&'),
      );
    expect(const Plotter().toSvg(document), contains('Hi&amp;'));
  });

  CadDocument modelWithInk() {
    return CadDocument()
      ..addEntity(
        const LineEntity(
          id: 1,
          props: EntityProps(color: CadColor.rgb(0x336699)),
          start: Vec2.zero(),
          end: Vec2(20, 0),
        ),
      )
      ..addEntity(const PointEntity(id: 2, position: Vec2(4, 4)))
      ..addEntity(
        const TextEntity(
          id: 3,
          position: Vec2(1, 2),
          content: 'Hi<x>',
          rotation: math.pi / 2,
        ),
      )
      ..addEntity(
        const SolidEntity(
          id: 4,
          corners: [Vec2(0, 6), Vec2(4, 6), Vec2(4, 9), Vec2(0, 9)],
        ),
      )
      ..addEntity(
        const ImageEntity(
          id: 5,
          reference: 'photo.png',
          origin: Vec2(12, 2),
          uVector: Vec2(6, 0),
          vVector: Vec2(0, 4),
        ),
      )
      ..addEntity(
        HatchEntity(
          id: 6,
          loops: [
            HatchLoop(
              vertices: Float64List.fromList([0, 12, 8, 12, 8, 18, 0, 18]),
            ),
            HatchLoop(
              vertices: Float64List.fromList([2, 14, 4, 14, 4, 16, 2, 16]),
              isOuter: false,
            ),
          ],
        ),
      );
  }

  test(
    'model-space SVG paints strokes, fills, text, points and image frames',
    () {
      final svg = const Plotter().toSvg(modelWithInk());
      expect(svg, contains('<path'));
      expect(svg, contains('<circle'));
      expect(svg, contains('<text'));
      expect(svg, contains('Hi&lt;x&gt;'));
      expect(svg, contains('fill-rule="evenodd"'));
      expect(svg, contains('#336699'));
      expect(svg, contains('rotate(-90'));
      // Labels go out after the geometry, the same order the painter uses for
      // its atlas batch.
      expect(svg.indexOf('<text'), greaterThan(svg.lastIndexOf('<path')));
    },
  );

  test(
    'model-space PDF paints the same ink including a rotated text run',
    () async {
      final pdf = String.fromCharCodes(
        await const Plotter().toPdf(modelWithInk()),
      );
      expect(pdf, startsWith('%PDF-'));
      expect(pdf, contains('/Text1 Do'));
      expect(pdf, contains('/SMask'));
      expect(pdf, contains('f*'));
      expect(pdf, contains(' re'));
      expect(pdf, contains('/ActualText'));
    },
  );

  test('a live viewport frames the paper window', () async {
    final document = modelWithInk();
    document.addLayout(
      const Layout(
        name: 'A3',
        blockName: '*Paper_Space',
        tabOrder: 1,
        plotRotation: 90,
        plotFit: true,
        plotOffsetX: 4,
        plotOffsetY: 2,
        viewports: [
          PaperViewport(
            paperBounds: Bounds2(10, 10, 120, 90),
            modelCenter: Vec2(10, 8),
            scale: 2,
          ),
        ],
      ),
    );
    document.addEntity(
      const LineEntity(id: 20, start: Vec2(15, 15), end: Vec2(40, 15)),
      blockName: '*Paper_Space',
    );

    final layout = document.layouts.last;
    final svg = const Plotter().toSvg(document, layout: layout);
    expect(svg, contains('clipPath'));
    expect(svg, contains('clip-path'));
    expect(svg, contains('rotate(-90'));
    expect(svg, contains('scale('));
    expect(
      svg,
      contains('<rect x="10.0" y="-90.0" width="110.0" height="80.0"'),
    );

    final pdf = String.fromCharCodes(
      await const Plotter().toPdf(document, layout: layout),
    );
    expect(pdf, startsWith('%PDF-'));
    expect(pdf, contains('W n'));
    expect(pdf, contains('Q'));
  });

  test('a plot window and a short stroke still produce a finite sheet', () {
    final document = CadDocument()
      ..addEntity(
        const LineEntity(id: 1, start: Vec2.zero(), end: Vec2(30, 0)),
      );
    document.addLayout(
      const Layout(
        name: 'Win',
        blockName: '*Paper_Space',
        tabOrder: 1,
        plotWindow: Bounds2(0, 0, 40, 20),
        plotScale: 2,
      ),
    );

    final svg = const Plotter().toSvg(
      document,
      layout: document.layouts.last,
      window: const Bounds2(0, 0, 40, 20),
    );
    expect(svg, contains('<svg'));
    expect(svg, isNot(contains('NaN')));
    expect(svg, contains('scale(2'));
  });

  test('a vanished paper size still plots onto a default sheet', () {
    final document = CadDocument();
    document.addLayout(
      const Layout(
        name: 'Sheet',
        blockName: '*Paper_Space',
        tabOrder: 1,
        paperWidth: 0,
        paperHeight: 0,
        plotFit: true,
      ),
    );

    final svg = const Plotter().toSvg(document, layout: document.layouts.last);
    expect(svg, startsWith('<?xml'));
    expect(svg, contains('297'));
    expect(svg, contains('210'));
  });

  test('a non-positive plot scale cannot invent a vanished sheet', () {
    final document = CadDocument()
      ..addEntity(
        const LineEntity(id: 1, start: Vec2.zero(), end: Vec2(10, 0)),
      );
    document.addLayout(
      const Layout(
        name: 'Sheet',
        blockName: '*Paper_Space',
        tabOrder: 1,
        plotScale: 0,
        plotOffsetX: 5,
      ),
    );

    final svg = const Plotter().toSvg(document, layout: document.layouts.last);
    expect(svg, contains('<svg'));
    expect(svg, isNot(contains('NaN')));
  });

  test('an empty drawing still produces a well-formed PDF sheet', () async {
    final pdf = await const Plotter().toPdf(CadDocument());
    expect(pdf, isNotEmpty);
    expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
  });

  test('a plot of a line is a well-formed PDF', () async {
    final document = CadDocument();
    final session = DocumentSession(id: 't', document: document);
    session.edit('line', (transaction) {
      transaction.add(
        LineEntity(id: 0, start: const Vec2.zero(), end: const Vec2(10, 5)),
      );
    });
    final pdf = await const Plotter().toPdf(document);
    final text = utf8.decode(pdf, allowMalformed: true);
    expect(pdf[0], 0x25); // %
    expect(text, startsWith('%PDF'));
    expect(text, contains('%%EOF'));
    expect(text, contains(' m\n'));
    expect(text, contains('\nS\n'));
    expect(text, contains('/MediaBox'));
  });

  test('a paper layout plot uses the sheet as the PDF page', () async {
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
            paperBounds: Bounds2(20, 20, 200, 160),
            modelCenter: Vec2(5, 2.5),
            scale: 1,
          ),
        ],
      ),
    );
    document.setActiveLayout('A3');
    document.addEntity(
      const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(10, 5)),
    );

    final text = utf8.decode(
      await const Plotter().toPdf(document),
      allowMalformed: true,
    );
    // 420 mm × 297 mm in points (72/25.4).
    expect(text, contains('1190.55'));
    expect(text, contains('841.88'));
    expect(text, contains('\nS\n'));
  });

  test('a 90 degree plot swaps the PDF page', () async {
    final document = CadDocument();
    document.addLayout(
      const Layout(
        name: 'A3',
        blockName: '*Paper_Space',
        tabOrder: 1,
        paperWidth: 420,
        paperHeight: 297,
        plotRotation: 90,
      ),
    );
    document.setActiveLayout('A3');

    final text = utf8.decode(
      await const Plotter().toPdf(document),
      allowMalformed: true,
    );
    expect(text, contains('841.88'));
    expect(text, contains('1190.55'));
    expect(text, contains('0 1 -1 0 297 0 cm'));

    final svg = const Plotter().toSvg(document);
    expect(svg, contains('width="297'));
    expect(svg, contains('height="420'));
    expect(svg, contains('rotate(-90'));
  });

  test('a stored plot window becomes the SVG page', () {
    final document = CadDocument();
    document.addLayout(
      const Layout(
        name: 'A3',
        blockName: '*Paper_Space',
        tabOrder: 1,
        paperWidth: 420,
        paperHeight: 297,
        plotWindow: Bounds2(10, 20, 110, 80),
      ),
    );
    document.setActiveLayout('A3');

    final svg = const Plotter().toSvg(document);
    expect(svg, contains('width="100'));
    expect(svg, contains('height="60'));
  });

  test('plot scale and offset place content on the sheet', () {
    final document = CadDocument();
    document.addLayout(
      const Layout(
        name: 'A3',
        blockName: '*Paper_Space',
        tabOrder: 1,
        paperWidth: 420,
        paperHeight: 297,
        plotScale: 0.5,
        plotOffsetX: 10,
        plotOffsetY: 20,
      ),
    );
    document.setActiveLayout('A3');

    final svg = const Plotter().toSvg(document);
    expect(svg, contains('width="420'));
    expect(svg, contains('height="297'));
    expect(svg, contains('translate(10.0 -20.0)'));
    expect(svg, contains('scale(0.5)'));
  });

  test('plot fit scales the window onto the sheet', () {
    final document = CadDocument();
    document.addLayout(
      const Layout(
        name: 'A4',
        blockName: '*Paper_Space',
        tabOrder: 1,
        paperWidth: 200,
        paperHeight: 100,
        plotWindow: Bounds2(0, 0, 20, 10),
        plotFit: true,
      ),
    );
    document.setActiveLayout('A4');

    final svg = const Plotter().toSvg(document);
    expect(svg, contains('width="200'));
    expect(svg, contains('height="100'));
    expect(svg, contains('scale(10.0)'));
  });

  test('a paper viewport plot pre-clips model geometry in SVG', () {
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
            paperBounds: Bounds2(20, 20, 200, 160),
            modelCenter: Vec2(5, 2.5),
            scale: 1,
          ),
        ],
      ),
    );
    document.setActiveLayout('A3');
    document.addEntity(
      const LineEntity(id: 0, start: Vec2(-100, 0), end: Vec2(400, 0)),
      blockName: document.modelSpaceBlockName,
    );

    final svg = const Plotter().toSvg(document);
    // The retained scene clips the model line to the paper viewport before
    // the vector writer sees it, so there is no clipPath wrapper any more.
    expect(svg, isNot(contains('clipPath')));
    expect(svg, contains('M 20.0 -87.5 L 200.0 -87.5'));
    expect(svg, isNot(contains('M 0.0 -0.0 L 400.0')));
    expect(
      svg,
      contains('<rect x="20.0" y="-160.0" width="180.0" height="140.0"'),
    );
  });

  test('a plot reuses one clip group for labels that share a window', () async {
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
            paperBounds: Bounds2(20, 20, 200, 160),
            modelCenter: Vec2.zero(),
            scale: 1,
          ),
        ],
      ),
    );
    document.setActiveLayout('A3');
    for (var i = 0; i < 4; i++) {
      document.addEntity(
        TextEntity(
          id: i + 1,
          position: Vec2(-10.0 + i * 5, 0),
          content: 'Label $i',
        ),
        blockName: document.modelSpaceBlockName,
      );
    }

    final svg = const Plotter().toSvg(document);
    expect('<clipPath'.allMatches(svg).length, 1);
    expect('clip-path='.allMatches(svg).length, 1);

    final pdf = String.fromCharCodes(await const Plotter().toPdf(document));
    expect('W n'.allMatches(pdf).length, 1);
  });

  test('a plot of a line is a well-formed SVG', () {
    final document = CadDocument();
    final session = DocumentSession(id: 't', document: document);
    session.edit('line', (transaction) {
      transaction.add(
        LineEntity(id: 0, start: const Vec2.zero(), end: const Vec2(10, 5)),
      );
    });
    final svg = const Plotter().toSvg(document);
    expect(svg, startsWith('<?xml'));
    expect(svg, contains('<svg'));
    expect(svg, contains('<path'));
    expect(svg, contains('</svg>'));
  });

  test('a viewport-frozen layer cannot invent plot strokes', () {
    final document = CadDocument()
      ..addEntity(
        const LineEntity(
          id: 1,
          props: EntityProps(layer: 'WALLS'),
          start: Vec2.zero(),
          end: Vec2(10, 0),
        ),
      );
    document.addLayout(
      const Layout(
        name: 'A3',
        blockName: '*Paper_Space',
        tabOrder: 1,
        viewports: [
          PaperViewport(
            paperBounds: Bounds2(10, 10, 110, 90),
            modelCenter: Vec2.zero(),
            frozenLayers: ['WALLS'],
          ),
        ],
      ),
    );

    final svg = const Plotter().toSvg(document, layout: document.layouts.last);
    expect(svg, isNot(contains('M 0')));
  });
}
