import 'package:fancad/fancad.dart';
import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:fancad/models/command_interaction.dart';
import 'package:fancad/services/command/interaction.dart';
import 'package:fancad_render/fancad_render.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/workbench.dart';

PointerDownEvent _down(int pointer) => PointerDownEvent(
  pointer: pointer,
  position: Offset.zero,
  buttons: kPrimaryMouseButton,
);

void main() {
  testWidgets('circle answers centre and radius through the hub', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;

    final pending = workspace.run('draw.circle');
    await tester.pump();
    await tester.pump();

    final field = find.byKey(const Key('canvas-interaction-field'));
    expect(field, findsOneWidget);
    expect(find.textContaining('Specify center'), findsWidgets);

    await tester.enterText(field, '0,0');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.pump();

    expect(find.textContaining('Specify radius'), findsWidgets);
    await tester.enterText(field, '5');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    final result = await pending;
    expect(result.status, CommandStatus.ok, reason: result.message);
    final circle = tab.document.entities.single as CircleEntity;
    expect(circle.center, Vec2.zero());
    expect(circle.radius, 5);
  });

  testWidgets('circle accepts canvas picks for centre and radius', (
    tester,
  ) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active!;
    workspace.setSnapEnabled(false);

    final pending = workspace.run('draw.circle');
    await tester.pump();
    await tester.pump();

    expect(tab.tools.activeTool, isA<PointPromptTool>());
    expect(tab.tools.acceptDynamicPoint(const Vec2(2, 3)), isTrue);
    await tester.pump();
    await tester.pump();

    final afterCenter = container.read(tabInteractionProvider(tab.session.id));
    expect(afterCenter, isA<DistanceInteractionModel>());
    expect((afterCenter as DistanceInteractionModel).anchor, const Vec2(2, 3));
    expect(tab.tools.activeTool, isA<PointPromptTool>());
    expect(tab.tools.acceptDynamicPoint(const Vec2(2, 8)), isTrue);
    await tester.pump();
    await tester.pump();

    final result = await pending;
    expect(result.status, CommandStatus.ok, reason: result.message);
    final circle = tab.document.entities.single as CircleEntity;
    expect(circle.center, const Vec2(2, 3));
    expect(circle.radius, 5);
  });

  testWidgets('Escape on the hub cancels the circle', (tester) async {
    final container = await pumpWorkbench(tester, document: true);
    final workspace = container.read(workspaceNotifierProvider.notifier);

    final pending = workspace.run('draw.circle');
    await tester.pump();
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();

    final result = await pending;
    expect(result.isCancelled, isTrue);
    expect(workspace.active!.tools.activeTool, isNot(isA<PointPromptTool>()));
  });
}
