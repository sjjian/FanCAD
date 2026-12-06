import 'dart:math' as math;

import 'package:fancad/commands/clipboard/copy_base.dart';
import 'package:fancad/commands/command_host.dart';
import 'package:fancad/commands/draw/attdef.dart';
import 'package:fancad/commands/draw/circle.dart';
import 'package:fancad/commands/draw/circle_ttr.dart';
import 'package:fancad/commands/draw/dim_angular.dart';
import 'package:fancad/commands/draw/dim_continue.dart';
import 'package:fancad/commands/draw/dim_linear.dart';
import 'package:fancad/commands/draw/dim_radius.dart';
import 'package:fancad/commands/draw/donut.dart';
import 'package:fancad/commands/draw/hatch.dart';
import 'package:fancad/commands/draw/line.dart';
import 'package:fancad/commands/draw/measure.dart';
import 'package:fancad/commands/draw/mtext.dart';
import 'package:fancad/commands/draw/point.dart';
import 'package:fancad/commands/draw/region.dart';
import 'package:fancad/commands/draw/text.dart';
import 'package:fancad/commands/edit/align.dart';
import 'package:fancad/commands/edit/block.dart';
import 'package:fancad/commands/edit/break_entity.dart';
import 'package:fancad/commands/edit/chamfer.dart';
import 'package:fancad/commands/edit/dim_tedit.dart';
import 'package:fancad/commands/edit/fillet.dart';
import 'package:fancad/commands/edit/insert.dart';
import 'package:fancad/commands/edit/lengthen.dart';
import 'package:fancad/commands/edit/minsert.dart';
import 'package:fancad/commands/edit/mirror.dart';
import 'package:fancad/commands/edit/offset.dart';
import 'package:fancad/commands/edit/polar_array.dart';
import 'package:fancad/commands/edit/trim.dart';
import 'package:fancad/commands/pro/mview.dart';
import 'package:fancad/commands/query/angle.dart';
import 'package:fancad/commands/query/distance.dart';
import 'package:fancad/commands/query/id.dart';
import 'package:fancad/commands/view/zoom_window.dart';
import 'package:fancad/services/clipboard.dart';
import 'package:fancad/commands/edit/rotate.dart';
import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late CadDocument document;
  late int lineId;

  setUp(() {
    document = CadDocument();
    final session = DocumentSession(id: 'preview', document: document);
    late int id;
    session.edit('LINE', (transaction) {
      id = transaction.add(
        const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(10, 0)),
      );
    });
    lineId = id;
  });

  test('circle preview follows the cursor radius', () {
    final preview = const DrawCircleCommand().preview(
      document,
      const CommandParams(values: {'center': Vec2.zero()}),
      const InputDecl(kind: InputKind.distance, name: 'radius', from: 'center'),
    );

    final shapes = preview!(const Vec2(4, 0));

    expect(shapes.whereType<OverlayArc>().single.radius, 4);
  });

  test('rotate preview turns the selection about the base', () {
    final preview = const EditRotateCommand().preview(
      document,
      CommandParams(
        values: {
          'ids': [lineId],
          'base': Vec2.zero(),
        },
      ),
      const InputDecl(kind: InputKind.angle, name: 'angle'),
    );

    final ghost = preview!(
      const Vec2(0, 10),
    ).whereType<OverlayPolyline>().first;

    expect(ghost.points.last.x, closeTo(0, 1e-9));
    expect(ghost.points.last.y, closeTo(10, 1e-9));
  });

  test('mirror preview reflects across the picked line', () {
    final preview = const EditMirrorCommand().preview(
      document,
      CommandParams(
        values: {
          'ids': [lineId],
          'first': Vec2.zero(),
        },
      ),
      const InputDecl(kind: InputKind.point, name: 'second'),
    );

    final ghost = preview!(
      const Vec2(0, 10),
    ).whereType<OverlayPolyline>().first;

    expect(ghost.points.last.x, closeTo(-10, 1e-9));
    expect(ghost.points.last.y, closeTo(0, 1e-9));
  });

  test('insert preview ghosts the block at the cursor', () {
    document.addEntity(
      const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(4, 0)),
      blockName: 'WIDGET',
    );

    final preview = const EditInsertCommand(CommandHost.none).preview(
      document,
      const CommandParams(values: {'name': 'WIDGET'}),
      const InputDecl(kind: InputKind.point, name: 'at'),
    );

    final ghost = preview!(
      const Vec2(10, 5),
    ).whereType<OverlayPolyline>().single;

    expect(ghost.points.first.x, closeTo(10, 1e-9));
    expect(ghost.points.first.y, closeTo(5, 1e-9));
    expect(ghost.points.last.x, closeTo(14, 1e-9));
    expect(ghost.points.last.y, closeTo(5, 1e-9));
  });

  test('linear dimension preview draws the dimension under the cursor', () {
    final preview = const DrawDimLinearCommand().preview(
      document,
      CommandParams(values: {'target': lineId}),
      const InputDecl(kind: InputKind.point, name: 'dimLine'),
    );

    final shapes = preview!(const Vec2(0, 5));

    expect(shapes, isNotEmpty);
  });

  test('aligned dimension preview uses the two picked origins', () {
    final preview = const DrawDimAlignedCommand().preview(
      document,
      const CommandParams(
        values: {'first': Vec2.zero(), 'second': Vec2(10, 10)},
      ),
      const InputDecl(kind: InputKind.point, name: 'dimLine'),
    );

    final shapes = preview!(const Vec2(0, 5));

    expect(shapes, isNotEmpty);
  });

  test('radius and diameter previews use the picked circle', () {
    final circle = document.addEntity(
      const CircleEntity(id: 0, center: Vec2.zero(), radius: 5),
    );

    final params = CommandParams(values: {'target': circle.id});
    const dimLine = InputDecl(kind: InputKind.point, name: 'dimLine');
    for (final preview in [
      const DrawDimRadiusCommand().preview(document, params, dimLine),
      const DrawDimDiameterCommand().preview(document, params, dimLine),
    ]) {
      expect(preview!(const Vec2(8, 0)), isNotEmpty);
    }
  });

  test('hatch and region previews outline the boundary at the pick', () {
    document.addEntity(
      EditOperations.rectangle(Vec2.zero(), const Vec2(10, 10))!,
    );
    const inside = InputDecl(kind: InputKind.point, name: 'inside');
    for (final preview in [
      const DrawHatchCommand().preview(document, const CommandParams(), inside),
      const DrawRegionCommand().preview(
        document,
        const CommandParams(),
        inside,
      ),
    ]) {
      final loop = preview!(
        const Vec2(5, 5),
      ).whereType<OverlayPolyline>().single;
      expect(loop.closed, isTrue);
      expect(loop.points, hasLength(4));
    }
  });

  test('angular dimension previews cover points, lines and an arc', () {
    const dimLine = InputDecl(kind: InputKind.point, name: 'dimLine');
    final previews = <PreviewBuilder?>[
      const DrawDimAngularCommand().preview(
        document,
        const CommandParams(
          values: {
            'vertex': Vec2.zero(),
            'first': Vec2(10, 0),
            'second': Vec2(0, 10),
          },
        ),
        dimLine,
      ),
    ];

    final horizontal = document.addEntity(
      const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(10, 0)),
    );
    final vertical = document.addEntity(
      const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(0, 10)),
    );
    previews.add(
      const DrawDimAngularCommand().preview(
        document,
        CommandParams(
          values: {'firstLine': horizontal.id, 'secondLine': vertical.id},
        ),
        dimLine,
      ),
    );

    final arc = document.addEntity(
      const ArcEntity(
        id: 0,
        center: Vec2.zero(),
        radius: 5,
        startAngle: 0,
        endAngle: math.pi / 2,
      ),
    );
    previews.add(
      const DrawDimAngularCommand().preview(
        document,
        CommandParams(values: {'arc': arc.id}),
        dimLine,
      ),
    );

    for (final preview in previews) {
      expect(preview!(const Vec2(5, 5)), isNotEmpty);
    }
  });

  test('dimension chain previews follow the next origin', () {
    final base = document.addEntity(
      DimensionOperations.linearDimension(
        Vec2.zero(),
        const Vec2(10, 0),
        const Vec2(0, 5),
      )!,
    );
    const next = InputDecl(kind: InputKind.point, name: 'next');
    final params = CommandParams(values: {'base': base.id});
    for (final preview in [
      const DrawDimContinueCommand().preview(document, params, next),
      const DrawDimBaselineCommand().preview(document, params, next),
    ]) {
      expect(preview!(const Vec2(20, 0)), isNotEmpty);
    }
  });

  test('fillet preview rounds the corner at the pick', () {
    final second = document.addEntity(
      const LineEntity(id: 0, start: Vec2(10, 0), end: Vec2(10, 10)),
    );
    final preview = const EditFilletCommand().preview(
      document,
      CommandParams(
        values: {'first': lineId, 'second': second.id, 'radius': 2.0},
      ),
      const InputDecl(kind: InputKind.point, name: 'pick1'),
    );

    expect(preview!(const Vec2(5, 0)), isNotEmpty);
  });

  test('chamfer preview bevels the corner at the pick', () {
    final second = document.addEntity(
      const LineEntity(id: 0, start: Vec2(10, 0), end: Vec2(10, 10)),
    );
    final preview = const EditChamferCommand().preview(
      document,
      CommandParams(
        values: {'first': lineId, 'second': second.id, 'dist1': 2.0},
      ),
      const InputDecl(kind: InputKind.point, name: 'pick1'),
    );

    expect(preview!(const Vec2(5, 0)), isNotEmpty);
  });

  test('trim preview shows the part that stays', () {
    final edge = document.addEntity(
      const LineEntity(id: 0, start: Vec2(5, -5), end: Vec2(5, 5)),
    );
    final preview = const EditTrimCommand().preview(
      document,
      CommandParams(
        values: {
          'edges': [edge.id],
          'target': lineId,
        },
      ),
      const InputDecl(kind: InputKind.point, name: 'pick'),
    );

    final ghost = preview!(const Vec2(8, 0)).whereType<OverlayPolyline>().first;

    expect(ghost.points.last.x, closeTo(5, 1e-9));
    expect(ghost.points.last.y, closeTo(0, 1e-9));
  });

  test('extend preview shows the lengthened curve', () {
    final edge = document.addEntity(
      const LineEntity(id: 0, start: Vec2(15, -5), end: Vec2(15, 5)),
    );
    final preview = const EditExtendCommand().preview(
      document,
      CommandParams(
        values: {
          'edges': [edge.id],
          'target': lineId,
        },
      ),
      const InputDecl(kind: InputKind.point, name: 'pick'),
    );

    final ghost = preview!(const Vec2(9, 0)).whereType<OverlayPolyline>().first;

    expect(ghost.points.last.x, closeTo(15, 1e-9));
    expect(ghost.points.last.y, closeTo(0, 1e-9));
  });

  test('text preview follows the insertion point', () {
    final preview = const DrawTextCommand().preview(
      document,
      const CommandParams(values: {'content': 'A'}),
      const InputDecl(kind: InputKind.point, name: 'at'),
    );

    final atOrigin = preview!(
      Vec2.zero(),
    ).whereType<OverlayPolyline>().first.points.first;
    final atCursor = preview(
      const Vec2(10, 5),
    ).whereType<OverlayPolyline>().first.points.first;

    expect(atCursor.x - atOrigin.x, closeTo(10, 1e-9));
    expect(atCursor.y - atOrigin.y, closeTo(5, 1e-9));
  });

  test('mtext preview follows the insertion point', () {
    final preview = const DrawMtextCommand().preview(
      document,
      const CommandParams(values: {'content': 'A\nB'}),
      const InputDecl(kind: InputKind.point, name: 'at'),
    );

    final atOrigin = preview!(
      Vec2.zero(),
    ).whereType<OverlayPolyline>().first.points.first;
    final atCursor = preview(
      const Vec2(10, 5),
    ).whereType<OverlayPolyline>().first.points.first;

    expect(atCursor.x - atOrigin.x, closeTo(10, 1e-9));
    expect(atCursor.y - atOrigin.y, closeTo(5, 1e-9));
  });

  test('line preview connects the start to the cursor', () {
    final preview = const DrawLineCommand().preview(
      document,
      const CommandParams(values: {'start': Vec2.zero()}),
      const InputDecl(kind: InputKind.point, name: 'end'),
    );

    final line = preview!(const Vec2(10, 5)).whereType<OverlayLine>().single;

    expect(line.from, Vec2.zero());
    expect(line.to, const Vec2(10, 5));
  });

  test('point preview marks the cursor', () {
    final preview = const DrawPointCommand().preview(
      document,
      const CommandParams(),
      const InputDecl(kind: InputKind.point, name: 'at'),
    );

    expect(
      preview!(const Vec2(3, 4)).whereType<OverlayPoint>().single.at,
      const Vec2(3, 4),
    );
  });

  test('donut preview draws the inner and outer rings', () {
    final preview = const DrawDonutCommand().preview(
      document,
      const CommandParams(values: {'inside': 4.0, 'outside': 10.0}),
      const InputDecl(kind: InputKind.point, name: 'center'),
    );

    final radii = preview!(
      const Vec2(1, 2),
    ).whereType<OverlayArc>().map((arc) => arc.radius).toList()..sort();

    expect(radii, [2.0, 5.0]);
  });

  test('circle TTR preview follows the tangent-side pick', () {
    final horizontal = document.addEntity(
      const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(10, 0)),
    );
    final vertical = document.addEntity(
      const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(0, 10)),
    );
    final preview = const DrawCircleTtrCommand().preview(
      document,
      CommandParams(
        values: {'first': horizontal.id, 'second': vertical.id, 'radius': 5.0},
      ),
      const InputDecl(kind: InputKind.point, name: 'pick1'),
    );

    expect(preview!(const Vec2(5, 0)), isNotEmpty);
  });

  test('block preview marks the base point', () {
    final preview = const EditBlockCommand(CommandHost.none).preview(
      document,
      CommandParams(
        values: {
          'ids': [lineId],
          'name': 'WIDGET',
        },
      ),
      const InputDecl(kind: InputKind.point, name: 'base'),
    );

    expect(
      preview!(const Vec2(3, 4)).whereType<OverlayPoint>().single.at,
      const Vec2(3, 4),
    );
  });

  test('minsert preview ghosts the whole grid at the cursor', () {
    document.addEntity(
      const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(4, 0)),
      blockName: 'WIDGET',
    );
    final preview = const EditMinsertCommand().preview(
      document,
      const CommandParams(
        values: {
          'name': 'WIDGET',
          'columns': 2,
          'rows': 2,
          'columnSpacing': 10.0,
          'rowSpacing': 10.0,
        },
      ),
      const InputDecl(kind: InputKind.point, name: 'at'),
    );

    expect(preview!(const Vec2(5, 5)), isNotEmpty);
  });

  test('polar array preview rotates the selection about the cursor', () {
    final preview = const EditPolarArrayCommand(CommandHost.none).preview(
      document,
      CommandParams(
        values: {
          'ids': [lineId],
          'count': 4,
          'fillAngle': 360.0,
        },
      ),
      const InputDecl(kind: InputKind.point, name: 'center'),
    );

    final shapes = preview!(Vec2.zero());

    expect(shapes, hasLength(3));
  });

  test('copy base preview marks the stored base point', () {
    final preview = CopyBaseCommand(ClipboardStore()).preview(
      document,
      const CommandParams(),
      const InputDecl(kind: InputKind.point, name: 'from'),
    );

    expect(
      preview!(const Vec2(3, 4)).whereType<OverlayPoint>().single.at,
      const Vec2(3, 4),
    );
  });

  test('lengthen preview marks the end that stays', () {
    final preview = const EditLengthenCommand().preview(
      document,
      CommandParams(values: {'target': lineId}),
      const InputDecl(kind: InputKind.point, name: 'pick'),
    );

    final shapes = preview!(const Vec2(9, 0));

    expect(shapes.whereType<OverlayPoint>().single.at, Vec2.zero());
    expect(shapes.whereType<OverlayPolyline>(), isNotEmpty);
  });

  test('attdef preview follows the insertion point', () {
    final preview = const DrawAttdefCommand().preview(
      document,
      const CommandParams(values: {'tag': 'ROOM'}),
      const InputDecl(kind: InputKind.point, name: 'at'),
    );

    final atOrigin = preview!(
      Vec2.zero(),
    ).whereType<OverlayPolyline>().first.points.first;
    final atCursor = preview(
      const Vec2(10, 5),
    ).whereType<OverlayPolyline>().first.points.first;

    expect(atCursor.x - atOrigin.x, closeTo(10, 1e-9));
    expect(atCursor.y - atOrigin.y, closeTo(5, 1e-9));
  });

  test('align preview moves the selection to the first destination', () {
    final preview = const EditAlignCommand().preview(
      document,
      CommandParams(
        values: {
          'ids': [lineId],
          'source1': Vec2.zero(),
        },
      ),
      const InputDecl(kind: InputKind.point, name: 'dest1'),
    );

    final ghost = preview!(const Vec2(0, 5)).whereType<OverlayPolyline>().first;

    expect(ghost.points.first.y, closeTo(5, 1e-9));
    expect(ghost.points.last.y, closeTo(5, 1e-9));
  });

  test('break preview shows the remaining pieces', () {
    final preview = const EditBreakCommand().preview(
      document,
      CommandParams(values: {'target': lineId, 'first': Vec2(2, 0)}),
      const InputDecl(kind: InputKind.point, name: 'second'),
    );

    final shapes = preview!(const Vec2(8, 0)).whereType<OverlayPolyline>();

    expect(shapes, hasLength(2));
  });

  test('dimension text preview follows the new point', () {
    final dim = document.addEntity(
      DimensionOperations.linearDimension(
        Vec2.zero(),
        const Vec2(10, 0),
        const Vec2(0, 5),
      )!,
    );
    final preview = const EditDimTeditCommand().preview(
      document,
      CommandParams(
        values: {
          'ids': [dim.id],
        },
      ),
      const InputDecl(kind: InputKind.point, name: 'at'),
    );

    expect(preview!(Vec2.zero()), isNotEmpty);
    expect(preview(const Vec2(10, 5)), isNotEmpty);
  });

  test('measure preview marks the spacing along the target', () {
    final preview = const DrawMeasureCommand().preview(
      document,
      CommandParams(values: {'target': lineId, 'spacing': 5.0}),
      const InputDecl(kind: InputKind.point, name: 'pick'),
    );

    final points = preview!(
      Vec2.zero(),
    ).whereType<OverlayPoint>().map((point) => point.at).toList();

    expect(points, [const Vec2(5, 0)]);
  });

  test('zoom window preview draws the rectangle', () {
    final preview = const ViewZoomWindowCommand(CommandHost.none).preview(
      document,
      const CommandParams(values: {'corner1': Vec2.zero()}),
      const InputDecl(kind: InputKind.point, name: 'corner2'),
    );

    final rect = preview!(const Vec2(10, 5)).whereType<OverlayRect>().single;

    expect(rect.from, Vec2.zero());
    expect(rect.to, const Vec2(10, 5));
  });

  test('mview preview draws the viewport rectangle', () {
    document.addLayout(
      const Layout(name: 'Sheet', blockName: '*Paper_Space', tabOrder: 1),
    );
    document.setActiveLayout('Sheet');
    final preview = const LayoutMviewCommand().preview(
      document,
      const CommandParams(values: {'corner1': Vec2.zero()}),
      const InputDecl(kind: InputKind.point, name: 'corner2'),
    );

    final rect = preview!(const Vec2(10, 5)).whereType<OverlayRect>().single;

    expect(rect.from, Vec2.zero());
    expect(rect.to, const Vec2(10, 5));
  });

  test('query distance preview draws the measured segment', () {
    final preview = const QueryDistanceCommand().preview(
      document,
      const CommandParams(values: {'from': Vec2.zero()}),
      const InputDecl(kind: InputKind.point, name: 'to'),
    );

    final line = preview!(const Vec2(10, 0)).whereType<OverlayLine>().single;

    expect(line.from, Vec2.zero());
    expect(line.to, const Vec2(10, 0));
  });

  test('query angle preview draws both rays', () {
    final preview = const QueryAngleCommand().preview(
      document,
      const CommandParams(
        values: {'vertex': Vec2.zero(), 'first': Vec2(10, 0)},
      ),
      const InputDecl(kind: InputKind.point, name: 'second'),
    );

    final shape = preview!(const Vec2(0, 10));

    expect(shape.whereType<OverlayLine>(), hasLength(2));
    expect(shape.whereType<OverlayPoint>(), hasLength(3));
  });

  test('query id preview marks the picked point', () {
    final preview = const QueryIdCommand().preview(
      document,
      const CommandParams(),
      const InputDecl(kind: InputKind.point, name: 'at'),
    );

    expect(
      preview!(const Vec2(3, 4)).whereType<OverlayPoint>().single.at,
      const Vec2(3, 4),
    );
  });

  test('offset preview moves the selection toward the cursor', () {
    final preview = const EditOffsetCommand().preview(
      document,
      CommandParams(
        values: {
          'ids': [lineId],
          'distance': 2.0,
        },
      ),
      const InputDecl(kind: InputKind.point, name: 'side'),
    );

    final ghost = preview!(const Vec2(0, 5)).whereType<OverlayPolyline>().first;

    expect(ghost.points.first.y, closeTo(2, 1e-9));
    expect(ghost.points.last.y, closeTo(2, 1e-9));
  });
}
