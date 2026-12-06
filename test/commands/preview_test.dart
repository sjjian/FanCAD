import 'package:fancad/commands/command_host.dart';
import 'package:fancad/commands/draw/circle.dart';
import 'package:fancad/commands/draw/dim_linear.dart';
import 'package:fancad/commands/draw/dim_radius.dart';
import 'package:fancad/commands/draw/mtext.dart';
import 'package:fancad/commands/draw/text.dart';
import 'package:fancad/commands/edit/insert.dart';
import 'package:fancad/commands/edit/mirror.dart';
import 'package:fancad/commands/edit/offset.dart';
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
