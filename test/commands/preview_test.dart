import 'package:fancad/commands/draw/circle.dart';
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
