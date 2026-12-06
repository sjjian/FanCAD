import 'package:fancad/screen/commands/declared_inputs.dart';
import 'package:fancad/screen/commands/draw/arc.dart';
import 'package:fancad/screen/commands/draw/circle.dart';
import 'package:fancad/screen/commands/draw/circle_3p.dart';
import 'package:fancad/screen/commands/draw/circle_diameter.dart';
import 'package:fancad/screen/commands/draw/ellipse.dart';
import 'package:fancad/screen/commands/draw/line.dart';
import 'package:fancad/screen/commands/draw/polygon.dart';
import 'package:fancad/screen/commands/draw/polyline.dart';
import 'package:fancad/screen/commands/draw/ray.dart';
import 'package:fancad/screen/commands/draw/rectangle.dart';
import 'package:fancad/screen/commands/draw/spline.dart';
import 'package:fancad/screen/commands/draw/xline.dart';
import 'package:fancad/screen/commands/edit/copy.dart';
import 'package:fancad/screen/commands/edit/move.dart';
import 'package:fancad/screen/commands/edit/stretch.dart';
import 'package:fancad/screen/commands/registry.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/workspace.dart';

void main() {
  test('canvas operations only name registered commands', () {
    final app = Headless(document: false);
    final ids = {for (final command in app.workspace.commands.all) command.id};

    expect(canvasOperations.keys.where((id) => !ids.contains(id)), isEmpty);
  });

  test('commands with a canvas gesture get their operation', () {
    expect(createCanvasOperation('draw.circle'), isA<CircleCenterRadius>());
    expect(createCanvasOperation('draw.circle2p'), isA<CircleDiameter>());
    expect(createCanvasOperation('draw.circle3p'), isA<CircleThreePoints>());
    expect(createCanvasOperation('draw.line'), isA<LineOperation>());
    expect(createCanvasOperation('draw.polyline'), isA<PolylineOperation>());
    expect(createCanvasOperation('draw.spline'), isA<SplineOperation>());
    expect(createCanvasOperation('edit.move'), isA<MoveOperation>());
    expect(createCanvasOperation('edit.copy'), isA<CopyOperation>());
    expect(createCanvasOperation('edit.stretch'), isA<StretchOperation>());
    expect(createCanvasOperation('draw.arc'), isA<ArcOperation>());
    expect(createCanvasOperation('draw.ellipse'), isA<EllipseOperation>());
    expect(createCanvasOperation('draw.polygon'), isA<PolygonOperation>());
    expect(createCanvasOperation('draw.ray'), isA<RayOperation>());
    expect(createCanvasOperation('draw.rectangle'), isA<RectangleOperation>());
    expect(createCanvasOperation('draw.xline'), isA<XlineOperation>());
  });

  test('commands without a custom gesture use the declared inputs', () {
    expect(
      createCanvasOperation('draw.rectangle'),
      isA<DeclaredInputsOperation>(),
    );
    expect(createCanvasOperation('layer.new'), isA<DeclaredInputsOperation>());
    expect(createCanvasOperation(null), isA<DeclaredInputsOperation>());
  });
}
