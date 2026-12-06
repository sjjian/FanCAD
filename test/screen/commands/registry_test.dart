import 'package:fancad/screen/commands/declared_inputs.dart';
import 'package:fancad/screen/commands/draw/line.dart';
import 'package:fancad/screen/commands/draw/polyline.dart';
import 'package:fancad/screen/commands/draw/spline.dart';
import 'package:fancad/screen/commands/registry.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/workspace.dart';

void main() {
  test('canvas operations only name registered commands', () {
    final app = Headless(document: false);
    final ids = {for (final command in app.workspace.commands.all) command.id};

    expect(canvasOperations.keys.where((id) => !ids.contains(id)), isEmpty);
  });

  test('only a local point run needs its own operation', () {
    expect(createCanvasOperation('draw.line'), isA<LineOperation>());
    expect(createCanvasOperation('draw.polyline'), isA<PolylineOperation>());
    expect(createCanvasOperation('draw.spline'), isA<SplineOperation>());
  });

  test('every other command uses the declared inputs', () {
    for (final id in [
      'draw.circle',
      'draw.circle2p',
      'draw.circle3p',
      'draw.rectangle',
      'draw.arc',
      'draw.polygon',
      'draw.ellipse',
      'draw.ray',
      'draw.xline',
      'edit.move',
      'edit.copy',
      'edit.rotate',
      'edit.scale',
      'edit.mirror',
      'edit.offset',
      'edit.pasteClip',
      'edit.pasteBlock',
      'layer.new',
    ]) {
      expect(
        createCanvasOperation(id),
        isA<DeclaredInputsOperation>(),
        reason: id,
      );
    }
    expect(createCanvasOperation(null), isA<DeclaredInputsOperation>());
  });
}
