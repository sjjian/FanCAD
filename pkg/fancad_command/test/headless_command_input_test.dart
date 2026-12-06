import 'package:fancad_command/host.dart';
import 'package:fancad_test/fancad_test.dart';
import 'package:test/test.dart';

void main() {
  eachCase(
    [
      (
        name: 'a missing keyword cannot invent an option',
        params: const <CommandParam>[
          KeywordInputSpec(name: 'mode', options: ['center', 'end']),
        ],
        invoke: (HeadlessCommandInput input) =>
            input.keyword('mode', ['center', 'end']),
      ),
      (
        name: 'a missing number cannot invent a value',
        params: const <CommandParam>[NumberInputSpec(name: 'n')],
        invoke: (HeadlessCommandInput input) => input.number('n'),
      ),
      (
        name: 'a missing integer cannot invent a value',
        params: const <CommandParam>[IntegerInputSpec(name: 'i')],
        invoke: (HeadlessCommandInput input) => input.integer('i'),
      ),
      (
        name: 'a missing text cannot invent a value',
        params: const <CommandParam>[TextInputSpec(name: 'name')],
        invoke: (HeadlessCommandInput input) => input.text('name'),
      ),
      (
        name: 'a missing distance cannot invent a measure',
        params: const <CommandParam>[DistanceInputSpec(name: 'len')],
        invoke: (HeadlessCommandInput input) => input.distance('len'),
      ),
      (
        name: 'a missing angle cannot invent a measure',
        params: const <CommandParam>[AngleInputSpec(name: 'rot')],
        invoke: (HeadlessCommandInput input) => input.angle('rot'),
      ),
      (
        name: 'an empty selection cannot invent a pick',
        params: const <CommandParam>[
          SelectionInputSpec(
            name: 'ids',
            description: 'Entities to operate on',
          ),
        ],
        invoke: (HeadlessCommandInput input) =>
            input.selection('Select objects:'),
      ),
    ],
    (c) {
      final input = HeadlessCommandInput(
        args: CommandArgs.empty(),
        params: c.params,
      );
      expect(() => c.invoke(input), throwsA(isA<CommandCancelled>()));
    },
  );

  test('a blank keyword cannot invent an option', () {
    expect(matchInputKeyword('  ', ['center', 'end']), isNull);
  });

  test('an ambiguous prefix cannot invent a keyword', () {
    expect(matchInputKeyword('c', ['center', 'close']), isNull);
    expect(matchInputKeyword('ce', ['center', 'close']), 'center');
    expect(matchInputKeyword('nope', ['center', 'end']), isNull);
  });

  test('a missing optional point cannot invent a coordinate', () async {
    final input = HeadlessCommandInput(
      args: CommandArgs.empty(),
      params: const <CommandParam>[PointInputSpec(name: 'at')],
    );
    expect(await input.pointOrNull('Specify point:'), isNull);
  });

  test(
    'ask resolves the same declared value as a convenience method',
    () async {
      final input = HeadlessCommandInput(
        args: CommandArgs({'n': 7}),
        params: const <CommandParam>[NumberInputSpec(name: 'n')],
      );
      expect(
        await input.ask(
          const NumberInputSpec(
            presentation: InputPresentation(action: 'n', placeholder: 'n'),
          ),
        ),
        7,
      );
    },
  );

  test('ask keeps an optional point optional', () async {
    final input = HeadlessCommandInput(
      args: CommandArgs.empty(),
      params: const <CommandParam>[PointInputSpec(name: 'at')],
    );
    expect(
      await input.ask(
        const PointInputSpec(
          presentation: InputPresentation(action: 'at', placeholder: 'at'),
          emptyPolicy: InputEmptyPolicy.finish,
        ),
      ),
      isNull,
    );
  });

  test(
    'a missing confirm uses the default rather than inventing yes',
    () async {
      final input = HeadlessCommandInput(
        args: CommandArgs.empty(),
        params: const <CommandParam>[ConfirmInputSpec(name: 'ok')],
      );
      expect(await input.confirm('ok?'), isFalse);
      expect(input.isCancelled, isFalse);
    },
  );

  test(
    'a missing number uses the default rather than inventing a value',
    () async {
      final input = HeadlessCommandInput(
        args: CommandArgs.empty(),
        params: const <CommandParam>[
          NumberInputSpec(name: 'n', defaultValue: 4),
        ],
      );
      expect(await input.number('n', defaultValue: 4), 4);
    },
  );

  test('a cancelled input cannot invent a point pick', () async {
    final input = HeadlessCommandInput(
      args: CommandArgs.empty(),
      params: const <CommandParam>[PointInputSpec(name: 'at')],
    )..cancel();
    expect(input.isCancelled, isTrue);
    expect(input.isInteractive, isFalse);
    expect(
      () => input.point('Specify point:'),
      throwsA(isA<CommandCancelled>()),
    );
  });

  test('ask collects a declared run of points', () async {
    final input = HeadlessCommandInput(
      args: CommandArgs({
        'a': [0, 0],
        'b': [10, 5],
      }),
      params: const <CommandParam>[
        PointInputSpec(name: 'a'),
        PointInputSpec(name: 'b'),
        PointInputSpec(name: 'c'),
      ],
    );
    final points = await input.ask(
      const PointRunInputSpec(
        presentation: InputPresentation(
          action: 'points',
          placeholder: 'points',
        ),
        minPoints: 2,
      ),
    );
    expect(points, isNotNull);
    expect(points!.length, 2);
    expect(points[0].x, 0);
    expect(points[1].y, 5);
  });

  test('ask refuses a point run shorter than its minimum', () async {
    final input = HeadlessCommandInput(
      args: CommandArgs({
        'a': [0, 0],
      }),
      params: const <CommandParam>[PointInputSpec(name: 'a')],
    );
    expect(
      () => input.ask(
        const PointRunInputSpec(
          presentation: InputPresentation(
            action: 'points',
            placeholder: 'points',
          ),
          minPoints: 2,
        ),
      ),
      throwsA(isA<CommandCancelled>()),
    );
  });

  test('ask enforces a validator before the command sees a value', () async {
    final input = HeadlessCommandInput(
      args: CommandArgs({'name': 'PART'}),
      params: const <CommandParam>[TextInputSpec(name: 'name')],
    );
    expect(
      () => input.ask(
        TextInputSpec(
          presentation: const InputPresentation(
            action: 'name',
            placeholder: 'name',
          ),
          validator: (raw) => raw == 'PART'
              ? const InputValidation.reject('PART already exists')
              : InputValidation.accept(raw),
        ),
      ),
      throwsA(
        isA<CommandCancelled>().having(
          (error) => error.reason,
          'reason',
          'PART already exists',
        ),
      ),
    );
  });

  test('ask accepts a value rewritten by a validator', () async {
    final input = HeadlessCommandInput(
      args: CommandArgs({'name': 'part'}),
      params: const <CommandParam>[TextInputSpec(name: 'name')],
    );
    final value = await input.ask(
      TextInputSpec(
        presentation: const InputPresentation(
          action: 'name',
          placeholder: 'name',
        ),
        validator: (raw) => InputValidation.accept(raw.toUpperCase()),
      ),
    );
    expect(value, 'PART');
  });
}
