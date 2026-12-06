import 'dart:io';

import 'package:fancad/l10n/l10n.dart';
import 'package:fancad/screen/commands/draw/line_interaction.dart';
import 'package:fancad/screen/widgets/interaction/canvas_pickers.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/command_session.dart';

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

Widget _app(Widget child) => MaterialApp(home: Scaffold(body: child));

CanvasPointRunPicker _picker(
  ToolController tools, {
  required ValueChanged<CanvasPointRun?> onDone,
  ValueChanged<int>? onPointsChanged,
  List<Vec2> initialPoints = const [],
}) => CanvasPointRunPicker(
  tools: tools,
  initialPoints: initialPoints,
  firstPrompt: 'Specify first point:',
  nextPrompt: 'Specify next point:',
  undoLabel: 'Undo',
  closeLabel: 'Close',
  finishLabel: 'Finish',
  onDone: onDone,
  onPointsChanged: onPointsChanged,
);

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(const Key('point-run-field')), text);
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pump();
}

void main() {
  testWidgets('typing points builds a run and Finish hands it back', (
    tester,
  ) async {
    final tools = _tools();
    CanvasPointRun? run;
    await tester.pumpWidget(
      _app(_picker(tools, onDone: (value) => run = value)),
    );
    await tester.pump();

    await _type(tester, '0,0');
    await _type(tester, '10,0');

    expect(find.byKey(const Key('point-run-finish')), findsOneWidget);
    await tester.tap(find.byKey(const Key('point-run-finish')));
    await tester.pump();

    expect(run!.points, [Vec2.zero(), const Vec2(10, 0)]);
    expect(run!.closed, isFalse);
    expect(tools.activeTool, isNot(isA<PointPromptTool>()));
  });

  testWidgets('the Undo button drops the last point', (tester) async {
    final tools = _tools();
    final counts = <int>[];
    CanvasPointRun? run;
    await tester.pumpWidget(
      _app(
        _picker(
          tools,
          onDone: (value) => run = value,
          onPointsChanged: counts.add,
        ),
      ),
    );
    await tester.pump();

    await _type(tester, '0,0');
    await _type(tester, '10,0');
    await _type(tester, '10,10');
    expect(counts, [1, 2, 3]);

    await tester.tap(find.byKey(const Key('point-run-undo')));
    await tester.pump();
    expect(counts, [1, 2, 3, 2]);

    await tester.tap(find.byKey(const Key('point-run-finish')));
    await tester.pump();
    expect(run!.points, [Vec2.zero(), const Vec2(10, 0)]);
  });

  testWidgets('Backspace on an empty field drops the last point', (
    tester,
  ) async {
    final tools = _tools();
    final counts = <int>[];
    await tester.pumpWidget(
      _app(_picker(tools, onDone: (_) {}, onPointsChanged: counts.add)),
    );
    await tester.pump();

    await _type(tester, '0,0');
    await _type(tester, '10,0');
    expect(counts, [1, 2]);

    await tester.tap(find.byKey(const Key('point-run-field')));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();

    expect(counts, [1, 2, 1]);
    expect(find.byKey(const Key('point-run-finish')), findsNothing);
    expect(find.byKey(const Key('point-run-undo')), findsOneWidget);
  });

  testWidgets('typing close seals the run after three points', (tester) async {
    final tools = _tools();
    CanvasPointRun? run;
    await tester.pumpWidget(
      _app(_picker(tools, onDone: (value) => run = value)),
    );
    await tester.pump();

    await _type(tester, '0,0');
    await _type(tester, '8,0');
    await _type(tester, '8,6');
    await _type(tester, 'close');

    expect(run!.closed, isTrue);
    expect(run!.points, hasLength(3));
  });

  testWidgets('the Close button seals the run', (tester) async {
    final tools = _tools();
    CanvasPointRun? run;
    await tester.pumpWidget(
      _app(_picker(tools, onDone: (value) => run = value)),
    );
    await tester.pump();

    await _type(tester, '0,0');
    await _type(tester, '8,0');
    expect(find.byKey(const Key('point-run-close')), findsNothing);
    await _type(tester, '8,6');
    expect(find.byKey(const Key('point-run-close')), findsOneWidget);

    await tester.tap(find.byKey(const Key('point-run-close')));
    await tester.pump();
    expect(run!.closed, isTrue);
    expect(run!.points, hasLength(3));
  });

  testWidgets('Escape finishes with what the run already holds', (
    tester,
  ) async {
    final tools = _tools();
    CanvasPointRun? run;
    await tester.pumpWidget(
      _app(_picker(tools, onDone: (value) => run = value)),
    );
    await tester.pump();
    await _type(tester, '0,0');
    await _type(tester, '10,0');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();

    expect(run!.points, [Vec2.zero(), const Vec2(10, 0)]);
    expect(tools.activeTool, isNot(isA<PointPromptTool>()));
  });

  testWidgets('a run with one point cancels instead of drawing', (
    tester,
  ) async {
    final tools = _tools();
    var done = false;
    CanvasPointRun? run;
    await tester.pumpWidget(
      _app(
        _picker(
          tools,
          onDone: (value) {
            done = true;
            run = value;
          },
        ),
      ),
    );
    await tester.pump();

    await _type(tester, '0,0');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();

    expect(done, isTrue);
    expect(run, isNull);
  });

  testWidgets('a supplied start point seeds the run', (tester) async {
    final tools = _tools();
    CanvasPointRun? run;
    await tester.pumpWidget(
      _app(
        _picker(
          tools,
          initialPoints: const [Vec2(2, 2)],
          onDone: (value) => run = value,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Specify next point:'), findsOneWidget);
    await _type(tester, '12,2');
    await tester.tap(find.byKey(const Key('point-run-finish')));
    await tester.pump();

    expect(run!.points, [const Vec2(2, 2), const Vec2(12, 2)]);
  });

  testWidgets('LineInteraction hands the run to the command as one step', (
    tester,
  ) async {
    final tools = _tools();
    final l10n = lookupAppLocalizations(const Locale('en'));
    const spec = CommandSpec(
      id: 'draw.line',
      title: 'Line',
      inputs: [
        InputDecl(kind: InputKind.point, name: 'start'),
        InputDecl(kind: InputKind.point, name: 'end', from: 'start'),
      ],
    );
    final session = FakeCommandSession(spec: spec, step: spec.inputs.first);

    await tester.pumpWidget(
      _app(
        LineInteraction(
          session,
          CanvasInteractionHost(tools: tools, l10n: l10n),
        ),
      ),
    );
    await tester.pump();

    await _type(tester, '0,0');
    await _type(tester, '10,0');
    await _type(tester, '10,10');
    await tester.tap(find.byKey(const Key('point-run-finish')));
    await tester.pump();

    final step = session.submitted.single as CommandStepValues;
    expect(step.values['start'], Vec2.zero());
    expect(step.values['end'], const Vec2(10, 10));
    expect(step.extras['closed'], isFalse);
    expect(step.extras['vertices'], [
      Vec2.zero(),
      const Vec2(10, 0),
      const Vec2(10, 10),
    ]);
  });

  testWidgets('LineInteraction starts from a value the caller supplied', (
    tester,
  ) async {
    final tools = _tools();
    final l10n = lookupAppLocalizations(const Locale('en'));
    const spec = CommandSpec(
      id: 'draw.line',
      title: 'Line',
      inputs: [
        InputDecl(kind: InputKind.point, name: 'start'),
        InputDecl(kind: InputKind.point, name: 'end', from: 'start'),
      ],
    );
    final session = FakeCommandSession(
      spec: spec,
      step: spec.inputs.last,
      values: CommandRun(spec, const {'start': Vec2(3, 4)}),
    );

    await tester.pumpWidget(
      _app(
        LineInteraction(
          session,
          CanvasInteractionHost(tools: tools, l10n: l10n),
        ),
      ),
    );
    await tester.pump();

    await _type(tester, '13,4');
    await tester.tap(find.byKey(const Key('point-run-finish')));
    await tester.pump();

    final step = session.submitted.single as CommandStepValues;
    expect(step.values['start'], const Vec2(3, 4));
    expect(step.values['end'], const Vec2(13, 4));
    expect(step.extras['vertices'], hasLength(2));
  });

  test('the line path no longer references the shared prompt bus', () {
    final line = File(
      'lib/screen/commands/draw/line_interaction.dart',
    ).readAsStringSync();
    final pickers = File(
      'lib/screen/widgets/interaction/canvas_pickers.dart',
    ).readAsStringSync();

    for (final bus in const [
      'InteractionTools',
      'prompts.',
      'CommandPromptState',
      'InputSession',
      'PendingEntry',
      'commandLine',
      'pointOrKeyword',
    ]) {
      expect(line, isNot(contains(bus)), reason: 'line references $bus');
      expect(
        pickers,
        isNot(contains(bus)),
        reason: 'the pickers reference $bus',
      );
    }
  });
}
