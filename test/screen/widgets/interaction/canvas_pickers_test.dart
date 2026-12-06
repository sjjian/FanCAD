import 'dart:io';

import 'package:fancad/commands/draw/circle.dart';
import 'package:fancad/screen/widgets/interaction/canvas_pickers.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _view = CadViewport(center: Vec2.zero(), scale: 1, size: Size(400, 300));

ToolController _tools() {
  final tools = ToolController(
    session: DocumentSession(id: 't', document: CadDocument()),
    viewportProvider: () => _view,
  );
  addTearDown(tools.dispose);
  tools.defaultTool = SelectionTool();
  return tools;
}

void main() {
  testWidgets('a typed point submits without the command prompt bus', (
    tester,
  ) async {
    final tools = _tools();
    Vec2? picked;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CanvasPointPicker(
            tools: tools,
            prompt: 'Center',
            onDone: (point) => picked = point,
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.enterText(
      find.byKey(const Key('point-picker-field')),
      '10,20',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    expect(picked, const Vec2(10, 20));
    expect(tools.activeTool, isNot(isA<PointPromptTool>()));
  });

  testWidgets('a typed distance measures from the anchor', (tester) async {
    final tools = _tools();
    double? distance;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CanvasDistancePicker(
            tools: tools,
            prompt: 'Radius',
            anchor: Vec2.zero(),
            onDone: (value) => distance = value,
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.enterText(
      find.byKey(const Key('distance-picker-field')),
      '3,4',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    expect(distance, 5);
  });

  test('the circle state path no longer references the shared prompt bus', () {
    final policy = File(
      'lib/screen/commands/interaction_policy.dart',
    ).readAsStringSync();
    final hub = File(
      'lib/screen/command_line/interaction_hub.dart',
    ).readAsStringSync();
    final surface = File(
      'lib/screen/workspace/canvas_interaction.dart',
    ).readAsStringSync();
    final pickers = File(
      'lib/screen/widgets/interaction/canvas_pickers.dart',
    ).readAsStringSync();

    for (final source in [policy, hub, surface, pickers]) {
      expect(source, isNot(contains('InteractionTools')));
      expect(source, isNot(contains('CommandPromptState')));
      expect(source, isNot(contains('InputSession')));
    }
    expect(
      File('lib/screen/commands/draw/circle_interaction.dart').existsSync(),
      isFalse,
      reason: 'circle runs on the state machine, not a bespoke widget',
    );
  });
}
