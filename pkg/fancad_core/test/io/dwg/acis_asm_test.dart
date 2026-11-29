import 'dart:math' as math;

import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_core/src/io/dwg/acis_asm.dart';
import 'package:test/test.dart';

/// A half annulus: inner radius 8 and outer radius 10, both left halves.
///
/// The `ellipse-curve` records carry the edge range, which is how GStarCAD
/// writes curved REGION boundaries inside an ASM body.
const _annulus = '''400 0 1 0
23 FanCAD test 14 ACIS 28.0.2 NT 24 Thu Jun 4 16:47:39 2026
1 1e-008 1e-010
body \$-1 \$1 \$-1 \$-1 #
lump \$-1 \$-1 \$2 \$0 #
shell \$-1 \$-1 \$-1 \$3 \$-1 \$1 #
face \$-1 \$-1 \$4 \$2 \$-1 \$5 reversed double out #
loop \$-1 \$-1 \$5 \$3 #
coedge \$-1 \$6 \$8 \$-1 \$7 forward \$4 \$-1 #
coedge \$-1 \$8 \$5 \$-1 \$9 forward \$4 \$-1 #
edge \$-1 \$13 \$14 \$5 \$19 forward #
coedge \$-1 \$10 \$6 \$-1 \$11 forward \$4 \$-1 #
edge \$-1 \$14 \$15 \$6 \$20 forward #
coedge \$-1 \$5 \$8 \$-1 \$12 forward \$4 \$-1 #
edge \$-1 \$15 \$16 \$8 \$17 forward #
edge \$-1 \$16 \$13 \$10 \$18 forward #
vertex \$-1 \$5 \$21 #
vertex \$-1 \$6 \$22 #
vertex \$-1 \$8 \$23 #
vertex \$-1 \$10 \$24 #
ellipse-curve \$-1 0 0 0 0 0 -1 0 -10 0 1 F 0 F 3.141592653589793 #
straight-curve \$-1 0 10 0 0 -1 0 F 0 F 2 #
ellipse-curve \$-1 0 0 0 0 0 1 0 8 0 1 F 0 F 3.141592653589793 #
straight-curve \$-1 0 -8 0 0 -1 0 F 0 F 2 #
point \$-1 0 8 0 #
point \$-1 0 -8 0 #
point \$-1 0 -10 0 #
point \$-1 0 10 0 #
End-of-ACIS-data
''';

/// A full ellipse marked `I I`: the edge's vertices select the arc, exactly
/// like an infinite `straight-curve` is cut by its vertices.
const _vertexCutCircle = '''400 0 1 0
23 FanCAD test 14 ACIS 28.0.2 NT 24 Thu Jun 4 16:47:39 2026
1 1e-008 1e-010
body \$-1 \$1 \$-1 \$-1 #
lump \$-1 \$-1 \$2 \$0 #
shell \$-1 \$-1 \$-1 \$3 \$-1 \$1 #
face \$-1 \$-1 \$4 \$2 \$-1 \$5 reversed double out #
loop \$-1 \$-1 \$5 \$3 #
coedge \$-1 \$6 \$7 \$-1 \$7 forward \$4 \$-1 #
coedge \$-1 \$5 \$5 \$-1 \$8 forward \$4 \$-1 #
edge \$-1 \$9 \$10 \$5 \$11 forward #
edge \$-1 \$10 \$9 \$6 \$12 forward #
vertex \$-1 \$5 \$13 #
vertex \$-1 \$6 \$14 #
ellipse-curve \$-1 0 0 0 0 0 1 1 0 0 1 I I #
straight-curve \$-1 1 0 0 0 1 0 F 0 F 1.4142135623730951 #
point \$-1 1 0 0 #
point \$-1 0 1 0 #
End-of-ACIS-data
''';

/// Two-line header, numeric coedge sense and a body `transform`, as older
/// ASM writers (and GStarCAD after a MOVE) produce them.
const _movedSquare = '''106 26 1 0
body \$-1 \$1 \$-1 \$-1 #
lump \$-1 \$-1 \$2 \$0 #
transform \$-1 1 0 0 0 1 0 0 0 1 100 200 0 1 no_rotate no_reflect no_shear #
shell \$-1 \$-1 \$-1 \$3 \$-1 \$1 #
face \$-1 \$-1 \$4 \$2 \$-1 \$5 forward double out #
loop \$-1 \$-1 \$6 \$3 #
coedge \$-1 \$7 \$9 \$-1 \$8 1 \$5 \$-1 #
coedge \$-1 \$9 \$6 \$-1 \$10 1 \$5 \$-1 #
edge \$-1 \$15 \$14 \$6 \$19 0 #
coedge \$-1 \$11 \$7 \$-1 \$12 1 \$5 \$-1 #
edge \$-1 \$16 \$15 \$7 \$20 0 #
coedge \$-1 \$6 \$9 \$-1 \$13 1 \$5 \$-1 #
edge \$-1 \$17 \$16 \$8 \$21 0 #
edge \$-1 \$14 \$17 \$10 \$22 0 #
vertex \$-1 \$4 \$23 #
vertex \$-1 \$5 \$24 #
vertex \$-1 \$7 \$25 #
vertex \$-1 \$9 \$26 #
plane-surface \$-1 0 0 0 0 0 1 1 0 0 forward_v I I I I #
straight-curve \$-1 0 0 0 1 0 0 0 0 #
straight-curve \$-1 10 0 0 0 1 0 0 0 #
straight-curve \$-1 10 10 0 -1 0 0 0 0 #
straight-curve \$-1 0 10 0 0 -1 0 0 0 #
point \$-1 0 0 0 #
point \$-1 10 0 0 #
point \$-1 10 10 0 #
point \$-1 0 10 0 #
End-of-ACIS-data
''';

void main() {
  test('ellipse-curve records keep their arcs instead of becoming chords', () {
    final loops = readAcisAsmLoopText(_annulus);
    expect(loops, isNotNull);
    final loop = loops!.single;
    expect(loop.curves, hasLength(4));

    final arcs = loop.curves.whereType<RegionConicArc>().toList();
    expect(arcs, hasLength(2));
    expect(arcs.map((arc) => arc.circularRadius), [8, 10]);

    final bounds = loop.bounds;
    expect(bounds.minX, closeTo(-10, 1e-9));
    expect(bounds.maxX, closeTo(0, 1e-9));
    expect(bounds.minY, closeTo(-10, 1e-9));
    expect(bounds.maxY, closeTo(10, 1e-9));

    final geometry = RegionGeometry.fromLoops(loops);
    expect(geometry.signedArea.abs(), closeTo(math.pi / 2 * (100 - 64), 1e-9));
  });

  test('an I I ellipse is cut by its edge vertices', () {
    final loop = readAcisAsmLoopText(_vertexCutCircle)!.single;
    final arc = loop.curves.whereType<RegionConicArc>().single;
    expect(arc.circularRadius, closeTo(1, 1e-9));
    expect(arc.sweep, closeTo(math.pi / 2, 1e-9));
    expect(arc.start.x, closeTo(1, 1e-9));
    expect(arc.start.y, closeTo(0, 1e-9));
    expect(arc.end.x, closeTo(0, 1e-9));
    expect(arc.end.y, closeTo(1, 1e-9));
  });

  test('numeric coedge sense and the body transform are applied', () {
    final loop = readAcisAsmLoopText(_movedSquare)!.single;
    expect(loop.curves, hasLength(4));
    expect(loop.length, closeTo(40, 1e-9));
    final bounds = loop.bounds;
    expect(bounds.minX, closeTo(100, 1e-9));
    expect(bounds.minY, closeTo(200, 1e-9));
    expect(bounds.maxX, closeTo(110, 1e-9));
    expect(bounds.maxY, closeTo(210, 1e-9));
    expect(loop.signedArea.abs(), closeTo(100, 1e-9));
  });
}
