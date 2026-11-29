import 'dart:math' as math;
import 'dart:typed_data';

import 'package:fancad_core/src/core.dart';
import 'package:fancad_test/fancad_test.dart';
import 'package:test/test.dart';

void main() {
  test('parse falls back to unknown', () {
    expect(EntityKind.parse('line'), EntityKind.line);
    expect(EntityKind.parse('nope'), EntityKind.unknown);
  });

  test('displayId is the DXF type and hexadecimal handle', () {
    expect(
      const LineEntity(id: 1, start: Vec2.zero(), end: Vec2(1, 0)).displayId,
      'LINE#1',
    );
    expect(
      const MTextEntity(
        id: 10306432,
        position: Vec2.zero(),
        content: 'A',
      ).displayId,
      'MTEXT#9D4380',
    );
    expect(
      const MTextEntity(
        id: 10306432,
        position: Vec2.zero(),
        content: 'A',
      ).toString(),
      'MTEXT#9D4380',
    );
  });

  eachCase(
    [
      (
        name: 'a vanished radius cannot invent an arc stroke',
        entity: const ArcEntity(
          id: 1,
          center: Vec2.zero(),
          radius: 0,
          startAngle: 0,
          endAngle: 1.5,
        ),
      ),
      (
        name: 'a vanished radius cannot invent a circle stroke',
        entity: const CircleEntity(id: 1, center: Vec2.zero(), radius: 0),
      ),
      (
        name: 'an empty polyline cannot invent a stroke',
        entity: PolylineEntity(id: 1, vertices: Float64List(0)),
      ),
      (
        name: 'a vanished direction cannot invent a ray',
        entity: const RayEntity(
          id: 1,
          origin: Vec2(3, 4),
          direction: Vec2.zero(),
        ),
      ),
      (
        name: 'an empty spline cannot invent a stroke',
        entity: SplineEntity(id: 1, controlPoints: Float64List(0)),
      ),
    ],
    (c) {
      expect(emit(c.entity).polylines, isEmpty);
    },
  );

  eachCase(
    [
      (
        name: 'an empty hatch cannot invent a fill',
        entity: const HatchEntity(id: 1, loops: []),
      ),
      (
        name: 'a lone vertex cannot invent a leader stroke',
        entity: LeaderEntity(id: 1, vertices: Float64List.fromList([0, 0])),
      ),
      (
        name: 'fewer than three corners cannot invent a solid fill',
        entity: const SolidEntity(id: 1, corners: [Vec2.zero(), Vec2(4, 0)]),
      ),
    ],
    (c) {
      final sink = emit(c.entity);
      expect(sink.fills, isEmpty);
      expect(sink.polylines, isEmpty);
    },
  );

  test('an out-of-range grip cannot invent a new control point', () {
    const line = LineEntity(id: 1, start: Vec2.zero(), end: Vec2(10, 0));
    expect(line.withGrip(-1, const Vec2(1, 1)), same(line));
    expect(line.withGrip(99, const Vec2(1, 1)), same(line));

    final unknown = UnknownEntity(id: 2, originalType: 'PROXY');
    expect(unknown.withGrip(0, const Vec2(4, 4)), same(unknown));
  });

  test('a point or unknown cannot invent an offset or a length', () {
    const point = PointEntity(id: 1, position: Vec2.zero());
    final unknown = UnknownEntity(id: 2, originalType: 'REGION');

    expect(point.offsetBy(2, const Vec2(1, 1)), isNull);
    expect(unknown.offsetBy(2, const Vec2(1, 1)), isNull);
    expect(point.reversed(), isNull);
    expect(unknown.reversed(), isNull);
    expect(point.pathLength, 0);
    expect(unknown.pathLength, 0);
    expect(point.signedArea, 0);
    expect(unknown.signedArea, 0);
  });

  test('missing or unknown JSON cannot invent drawable geometry', () {
    final unknown = CadEntity.fromJson(const {});
    expect(unknown, isA<UnknownEntity>());
    expect(unknown.computeBounds().isEmpty, isTrue);
    expect((unknown as UnknownEntity).originalType, 'UNKNOWN');

    expect(CadEntity.fromJson(const {'type': 'nope'}), isA<UnknownEntity>());

    final line = CadEntity.fromJson(const {'type': 'line'}) as LineEntity;
    expect(line.start, const Vec2.zero());
    expect(line.end, const Vec2.zero());
    expect(line.length, 0);

    final circle = CadEntity.fromJson(const {'type': 'circle'}) as CircleEntity;
    expect(circle.center, const Vec2.zero());
    expect(circle.radius, 0);

    final polyline =
        CadEntity.fromJson(const {'type': 'polyline'}) as PolylineEntity;
    expect(polyline.vertices, isEmpty);
  });

  test('every entity kind survives a JSON round trip', () {
    final entities = <CadEntity>[
      const ArcEntity(
        id: 1,
        center: Vec2(2, 3),
        radius: 5,
        startAngle: 0.2,
        endAngle: 1.4,
      ),
      const EllipseEntity(
        id: 2,
        center: Vec2.zero(),
        majorAxis: Vec2(10, 0),
        ratio: 0.5,
        startParam: 0.1,
        endParam: math.pi,
      ),
      SplineEntity(
        id: 3,
        controlPoints: Float64List.fromList([0, 0, 4, 4, 8, 0]),
        knots: const [0, 0, 0, 1, 1, 1],
        weights: const [1, 1, 1],
        degree: 2,
        closed: true,
        fitPoints: Float64List.fromList([0, 0, 8, 0]),
      ),
      const PointEntity(id: 4, position: Vec2(7, 8)),
      const TextEntity(
        id: 5,
        position: Vec2(1, 2),
        content: 'NOTE',
        height: 3,
        rotation: 0.4,
        widthFactor: 1.2,
        obliqueAngle: 0.1,
        hAlign: TextHAlign.center,
        vAlign: TextVAlign.top,
      ),
      const MTextEntity(
        id: 6,
        position: Vec2(3, 4),
        content: r'A\PB',
        height: 4,
        rotation: 0.2,
        rectangleWidth: 12,
        attachment: 5,
      ),
      const InsertEntity(
        id: 7,
        blockName: 'CELL',
        position: Vec2(1, 1),
        scale: Vec2(2, 3),
        rotation: 0.5,
        columnCount: 2,
        rowCount: 3,
        columnSpacing: 8,
        rowSpacing: 6,
        attributes: {'NO': 'A-01'},
      ),
      const AttdefEntity(
        id: 16,
        position: Vec2(2, 3),
        tag: 'NO',
        prompt: 'Drawing number',
        defaultValue: 'A-00',
        height: 3.5,
        invisible: true,
      ),
      const AttribEntity(
        id: 17,
        position: Vec2(4, 5),
        tag: 'NO',
        value: 'A-01',
        height: 3.5,
      ),
      HatchEntity(
        id: 8,
        solid: false,
        patternName: 'ANSI31',
        patternAngle: 0.3,
        patternScale: 2,
        loops: [
          HatchLoop(
            vertices: Float64List.fromList([0, 0, 10, 0, 10, 10, 0, 10]),
          ),
          HatchLoop(
            vertices: Float64List.fromList([2, 2, 4, 2, 4, 4, 2, 4]),
            isOuter: false,
          ),
        ],
      ),
      const DimensionEntity(
        id: 9,
        blockName: '*D1',
        definitionPoints: [Vec2.zero(), Vec2(10, 0), Vec2(5, 4)],
        textPosition: Vec2(5, 4),
        measurement: 10,
        overrideText: '10',
        dimensionType: 1,
        sourceIds: [3],
      ),
      LeaderEntity(
        id: 10,
        vertices: Float64List.fromList([0, 0, 4, 4, 8, 4]),
        hasArrowHead: false,
      ),
      MLeaderEntity(
        id: 21,
        vertices: Float64List.fromList([0, 0, 6, 6, 12, 6]),
        content: 'ML',
        textPosition: const Vec2(12, 6),
        textHeight: 2.5,
      ),
      const SolidEntity(
        id: 11,
        corners: [Vec2.zero(), Vec2(4, 0), Vec2(4, 3), Vec2(0, 3)],
      ),
      const RayEntity(id: 12, origin: Vec2(1, 2), direction: Vec2(0, 1)),
      const XLineEntity(id: 13, origin: Vec2(2, 3), direction: Vec2(1, 1)),
      const ShapeEntity(
        id: 18,
        position: Vec2(6, 7),
        size: 2,
        rotation: 0.5,
        widthFactor: 0.8,
        obliqueAngle: 0.15,
        shapeNumber: 131,
        styleName: 'SHAPES',
      ),
      const ImageEntity(
        id: 14,
        reference: 'photo.png',
        origin: Vec2.zero(),
        uVector: Vec2(10, 0),
        vVector: Vec2(0, 8),
      ),
      UnknownEntity(
        id: 15,
        originalType: 'ACAD_PROXY',
        proxyBounds: const Bounds2(1, 2, 3, 4),
      ),
    ];

    for (final entity in entities) {
      final restored = CadEntity.fromJson(entity.toJson());
      expect(restored.kind, entity.kind, reason: entity.kind.name);
      expect(restored.id, entity.id);
      expect(restored.toJson(), entity.toJson());
    }
  });

  test('map points and numeric alignments still parse', () {
    final point =
        CadEntity.fromJson(const {
              'type': 'point',
              'position': {'x': 3, 'y': 4},
            })
            as PointEntity;
    expect(point.position, const Vec2(3, 4));

    final text =
        CadEntity.fromJson(const {
              'type': 'text',
              'position': [0, 0],
              'text': 'A',
              'hAlign': 1,
              'vAlign': 3,
            })
            as TextEntity;
    expect(text.hAlign, TextHAlign.center);
    expect(text.vAlign, TextVAlign.top);

    final hatch =
        CadEntity.fromJson(const {
              'type': 'hatch',
              'loops': [
                'nope',
                {
                  'outer': false,
                  'points': [
                    [1, 2],
                    [3, 4],
                  ],
                },
              ],
            })
            as HatchEntity;
    expect(hatch.loops, hasLength(1));
    expect(hatch.loops.single.isOuter, isFalse);
    expect(hatch.loops.single.pointCount, 2);
  });
}
