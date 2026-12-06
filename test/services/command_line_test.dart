import 'dart:async';
import 'dart:math' as math;

import 'package:fancad/fancad.dart';
import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fancad/models/command_interaction.dart';
import 'package:flutter_test/flutter_test.dart';

CommandPromptState promptState() {
  final state = CommandPromptState();
  addTearDown(state.dispose);
  return state;
}

void main() {
  group('CoordinateParser', () {
    test('absolute, relative and polar forms resolve to a point', () {
      expect(CoordinateParser.parse('10,20'), const Vec2(10, 20));
      expect(
        CoordinateParser.parse('@5,0', base: const Vec2(2, 3)),
        const Vec2(7, 3),
      );
      expect(CoordinateParser.parse('@5,0'), isNull);
      final polar = CoordinateParser.parse('@10<90', base: Vec2.zero());
      expect(polar!.x, closeTo(0, 1e-9));
      expect(polar.y, closeTo(10, 1e-9));
      expect(CoordinateParser.parse(''), isNull);
      expect(CoordinateParser.parse('nope'), isNull);
      expect(CoordinateParser.parseDistance('2.5'), 2.5);
      expect(CoordinateParser.parseDistance('x'), isNull);
      expect(CoordinateParser.parseAngle('<90'), closeTo(math.pi / 2, 1e-12));
    });

    test('an absolute polar point and a bare angle still parse', () {
      final polar = CoordinateParser.parse('10<90');
      expect(polar!.x, closeTo(0, 1e-9));
      expect(polar.y, closeTo(10, 1e-9));
      expect(CoordinateParser.parse('@<45', base: Vec2.zero()), isNull);
      expect(CoordinateParser.parseAngle('180'), closeTo(math.pi, 1e-12));
      expect(CoordinateParser.parseDistance('inf'), isNull);
      expect(
        CoordinateParser.parse('@10<45', base: Vec2.zero())!.x,
        closeTo(10 * math.cos(math.pi / 4), 1e-9),
      );
    });
  });

  CommandLineNotifier commandLine({int? historyLimit}) {
    final container = ProviderContainer(
      overrides: [
        settingsProvider.overrideWithValue(SettingsStore.inMemory()),
        if (historyLimit != null)
          commandLineHistoryLimitOverrideProvider.overrideWithValue(
            historyLimit,
          ),
      ],
    );
    addTearDown(container.dispose);
    return container.read(commandLineNotifierProvider.notifier);
  }

  group('CommandLineNotifier', () {
    test('empty writes are ignored and the history is capped', () {
      final line = commandLine(historyLimit: 2);
      line.write('');
      expect(line.state.lines, isEmpty);
      line.write('one\ntwo\nthree');
      expect(line.state.lines.map((item) => item.text), ['two', 'three']);
      line.clear();
      expect(line.state.lines, isEmpty);
    });

    test('prompts, status and recall follow the active tab', () {
      final line = commandLine();
      line.setActiveTab('a');

      line
          .request(
            PendingEntry(
              message: 'A point:',
              completer: Completer<Object?>(),
              accept: (raw) => CoordinateParser.parse(raw),
            ),
            tabId: 'a',
          )
          .ignore();
      expect(line.pending?.message, 'A point:');
      expect(line.activePrompt?.message, 'A point:');

      line.setActiveTab('b');
      expect(line.pending, isNull);
      expect(line.activePrompt, isNull);
      expect(line.submit('B1'), 'B1');
      expect(line.state.entered, ['B1']);

      line
          .request(
            PendingEntry(
              message: 'B point:',
              completer: Completer<Object?>(),
              accept: (raw) => CoordinateParser.parse(raw),
            ),
            tabId: 'b',
          )
          .ignore();
      expect(line.pending?.message, 'B point:');

      line.setActiveTab('a');
      expect(line.pending?.message, 'A point:');
      expect(line.state.entered, isEmpty);

      line.setStatus('A idle', tabId: 'a');
      line.setActiveTab('b');
      expect(line.state.status, isEmpty);
      line.setActiveTab('a');
      expect(line.state.status, 'A idle');

      line.cancelPendingFor('b', 'Done with B');
      expect(line.pending?.message, 'A point:');
      line.cancelPendingFor('a');
      expect(line.pending, isNull);
    });

    test('a leftover log click offers text without submitting it', () {
      final line = commandLine();
      line.offerInput('LINE');
      expect(line.state.offeredInput, 'LINE');
      expect(line.takeOfferedInput(), 'LINE');
      expect(line.state.offeredInput, isNull);
      expect(line.submit('LINE'), 'LINE');
    });

    test('a rejected value stays in the prompt as an inline error', () async {
      final line = commandLine();
      final state = promptState();
      final entry = PendingEntry(
        message: 'From point:',
        completer: Completer<Object?>(),
        accept: (raw) => CoordinateParser.parse(raw),
      )..state = state;
      final future = line.request(entry);
      expect(line.isAwaitingInput, isTrue);
      expect(line.submit('nope'), isNull);
      expect(line.isAwaitingInput, isTrue);
      expect(state.view.error, 'Invalid value: “nope”.');
      expect(
        line.state.lines.where((item) => item.level == HistoryLevel.error),
        isEmpty,
      );
      expect(line.submit('1,2'), isNull);
      expect(await future, const Vec2(1, 2));
      expect(line.isAwaitingInput, isFalse);
      expect(state.view.error, isNull);
    });

    test('a candidate prompt names the value it could not match', () async {
      final line = commandLine();
      final state = promptState();
      final candidates = InputCandidates(
        source: () => const [InputCandidate(value: 'PART', label: 'PART')],
      );
      final pending = line.request(
        PendingEntry(
          message: 'Block name:',
          completer: Completer<Object?>(),
          candidates: candidates,
          accept: (raw) => raw == 'PART' ? raw : null,
        )..state = state,
      );
      expect(line.submit('NOPE'), isNull);
      expect(line.isAwaitingInput, isTrue);
      expect(state.view.error, 'No match for “NOPE”.');
      line.cancelPending();
      await expectLater(pending, throwsA(isA<CommandCancelled>()));
    });

    test(
      'empty Enter keeps a required prompt open, and recall walks history',
      () async {
        final line = commandLine();
        final state = promptState();
        final pending = line.request(
          PendingEntry(
            message: 'Point:',
            completer: Completer<Object?>(),
            accept: (raw) => raw.isEmpty ? null : raw,
          )..state = state,
        );
        expect(line.submit(''), isNull);
        expect(line.isAwaitingInput, isTrue);
        expect(state.view.error, 'A value is required.');

        expect(line.supplyFromPointer(const Vec2(4, 5)), isTrue);
        expect(await pending, const Vec2(4, 5));
        expect(line.isAwaitingInput, isFalse);

        line.submit('A');
        line.submit('B');
        expect(line.recallPrevious(), 'B');
        expect(line.recallPrevious(), 'A');
        expect(line.recallNext(), 'B');
        expect(line.recallNext(), '');
      },
    );

    test(
      'empty Enter finishes a prompt that allows an explicit finish',
      () async {
        final line = commandLine();
        final finished = line.request(
          PendingEntry(
            message: 'Next point:',
            completer: Completer<Object?>(),
            accept: (raw) => raw.isEmpty ? null : raw,
            allowFinish: true,
          ),
        );
        expect(line.submit(''), isNull);
        expect(line.isAwaitingInput, isFalse);
        await expectLater(finished, completes);
      },
    );

    test(
      'status, errors and a superseding prompt cannot leave a stale wait',
      () async {
        final line = commandLine();
        line.writeError('bad');
        line.writeSuccess('ok');
        line.setStatus('LINE');
        expect(line.state.status, 'LINE');
        expect(line.state.lines.map((item) => item.level), [
          HistoryLevel.error,
          HistoryLevel.success,
        ]);

        final first = line.request(
          PendingEntry(
            message: 'First:',
            completer: Completer<Object?>(),
            accept: (raw) => raw,
          ),
        );
        final second = line.request(
          PendingEntry(
            message: 'Second:',
            completer: Completer<Object?>(),
            accept: (raw) => raw,
            allowEmpty: true,
          ),
        );
        await expectLater(first, throwsA(isA<CommandCancelled>()));
        expect(line.submit(''), isNull);
        expect(await second, '');
      },
    );

    test('Escape cancels a leftover prompt instead of hanging', () async {
      final line = commandLine();
      expect(line.supplyFromPointer(const Vec2.zero()), isFalse);

      final pending = line.request(
        PendingEntry(
          message: 'Point:',
          completer: Completer<Object?>(),
          accept: (raw) => raw,
        ),
      );
      line.cancelPending();
      await expectLater(pending, throwsA(isA<CommandCancelled>()));
      expect(line.isAwaitingInput, isFalse);
    });
  });

  test('a text prompt does not ask for a drawing pick', () {
    final l10n = lookupAppLocalizations(const Locale('zh'));
    expect(commandLineHint(l10n, CommandPromptKind.text), '输入文字后回车');
    expect(commandLineHint(l10n, CommandPromptKind.point), '在图纸中拾取，或输入坐标');
    expect(commandLineHint(l10n, CommandPromptKind.number), '输入数值');
    expect(commandLineHint(l10n, CommandPromptKind.measure), '在图纸中拾取，或输入数值');
  });
}
