import 'package:fancad_command/host.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:test/test.dart';

void main() {
  group('Disposable', () {
    test('a callback runs once and a bag tears children down in reverse', () {
      final order = <String>[];
      final bag = DisposableBag(debugLabel: 't');
      bag.addCallback(() => order.add('first'));
      bag.add(Disposable.callback(() => order.add('second')));
      expect(bag.length, 2);
      bag.dispose();
      expect(order, ['second', 'first']);
      expect(bag.isDisposed, isTrue);
      bag.dispose();
      expect(order, ['second', 'first']);
    });

    test('adding to a disposed bag disposes the child immediately', () {
      var ran = false;
      final bag = DisposableBag()..dispose();
      bag.add(Disposable.callback(() => ran = true));
      expect(ran, isTrue);
      expect(bag.length, 0);
      Disposable.noop.dispose();
    });

    test('disposing twice cannot invent a second teardown', () {
      var runs = 0;
      final disposable = Disposable.callback(() => runs++);
      disposable.dispose();
      disposable.dispose();
      expect(runs, 1);
      Disposable.noop.dispose();
    });
  });

  group('CommandArgs', () {
    test('decodes the wire shapes commands actually receive', () {
      final args = tagged(
        {
          'label': 'WORK',
          'count': '3',
          'scale': 2.5,
          'flag': 'yes',
          'off': '0',
          'at': '1,2',
          'ids': '4, 5 6',
          'one': 9,
          'list': [1, '2'],
          'payload': <String, Object?>{'k': 1},
        },
        const [
          TextInputSpec(name: 'label'),
          IntegerInputSpec(name: 'count'),
          NumberInputSpec(name: 'scale'),
          ConfirmInputSpec(name: 'flag'),
          ConfirmInputSpec(name: 'off'),
          PointInputSpec(name: 'at'),
          SelectionInputSpec(name: 'ids', minCount: 0),
          EntityInputSpec(name: 'one'),
          SelectionInputSpec(name: 'list', minCount: 0),
          JsonInputSpec(name: 'payload'),
        ],
      );
      expect(args.text('label'), 'WORK');
      expect(args.integer('count'), 3);
      expect(args.number('scale'), 2.5);
      expect(args.boolean('flag'), isTrue);
      expect(args.boolean('off'), isFalse);
      expect(args.point('at'), const Vec2(1, 2));
      expect(args.ids('ids'), [4, 5, 6]);
      expect(args.ids('one'), [9]);
      expect(args.ids('list'), [1, 2]);
      expect(args.object('payload'), {'k': 1});
      expect(args.has('label'), isTrue);
      expect(CommandArgs.empty().isEmpty, isTrue);
    });

    test('decodes the tagged values a tool call sends', () {
      final args = CommandArgs({
        'label': {'kind': 'text', 'value': 'WALLS'},
        'count': {'kind': 'number', 'value': 3},
        'flag': {'kind': 'boolean', 'value': true},
        'at': {'kind': 'point', 'x': 1, 'y': 2},
        'ids': {
          'kind': 'selection',
          'ids': [4, 5],
        },
        'one': {'kind': 'entity', 'id': 9},
        'vertices': {
          'kind': 'points',
          'points': [
            [0, 0],
            [10, 5],
          ],
        },
        'payload': {
          'kind': 'json',
          'value': {'k': 1},
        },
        'shape': {'kind': 'circle', 'r': 5},
        'window': {
          'kind': 'json',
          'value': [0, 0, 10, 10],
        },
      });
      expect(args.text('label'), 'WALLS');
      expect(args.integer('count'), 3);
      expect(args.boolean('flag'), isTrue);
      expect(args.point('at'), const Vec2(1, 2));
      expect(args.ids('ids'), [4, 5]);
      expect(args.ids('one'), [9]);
      expect(args.points('vertices'), const [Vec2(0, 0), Vec2(10, 5)]);
      expect(args.object('payload'), {'k': 1});
      expect(args.object('shape'), {'kind': 'circle', 'r': 5});
      expect(args.json('window'), [0, 0, 10, 10]);
    });

    test('parsePoint accepts lists, maps and Vec2', () {
      expect(CommandArgs.parsePoint(const Vec2(1, 2)), const Vec2(1, 2));
      expect(CommandArgs.parsePoint([3, 4]), const Vec2(3, 4));
      expect(CommandArgs.parsePoint(['5', '6']), const Vec2(5, 6));
      expect(CommandArgs.parsePoint({'x': 7, 'y': 8}), const Vec2(7, 8));
      expect(CommandArgs.parsePoint('nope'), isNull);
      expect(CommandArgs.parsePoint({'x': 1}), isNull);
      expect(CommandArgs.parsePoint([1]), isNull);
    });

    test('a maybe keyword cannot invent a boolean', () {
      final args = CommandArgs({
        'flag': 'maybe',
        'count': 'nope',
        'scale': true,
      });
      expect(args.boolean('flag'), isNull);
      expect(args.integer('count'), isNull);
      expect(args.number('scale'), isNull);
      expect(args.boolean('missing'), isNull);
    });

    test('a broken point or id list cannot invent a pick', () {
      final args = CommandArgs({
        'at': '1,',
        'ids': 'nope',
        'payload': [1, 2],
      });
      expect(args.point('at'), isNull);
      expect(args.ids('ids'), isNull);
      expect(args.object('payload'), isNull);
    });

    test('leftover point lists still parse as vertices', () {
      expect(CommandArgs.parsePoints('[[0,0],[10,0],[10,10]]'), const [
        Vec2.zero(),
        Vec2(10, 0),
        Vec2(10, 10),
      ]);
      expect(
        CommandArgs.parsePoints({
          'vertices': [
            {'x': 0, 'y': 0},
            {'x': 4, 'y': 1},
          ],
        }),
        const [Vec2.zero(), Vec2(4, 1)],
      );
      expect(
        CommandArgs.parsePoints({
          '0': [0, 0],
          '1': [2, 3],
        }),
        const [Vec2.zero(), Vec2(2, 3)],
      );
      expect(CommandArgs.parsePoints([0, 0, 8, 0, 8, 4]), const [
        Vec2.zero(),
        Vec2(8, 0),
        Vec2(8, 4),
      ]);
      expect(CommandArgs.parsePoints({'leftover': true}), isEmpty);
      expect(
        tagged(
          {
            'vertices': [
              [1, 2],
              [3, 4],
            ],
          },
          const [PointRunInputSpec(name: 'vertices')],
        ).points('points'),
        const [Vec2(1, 2), Vec2(3, 4)],
      );
    });
  });

  group('InputSpec', () {
    test('JSON schema matches the parameter kind', () {
      Map<String, Object?> kindOf(Map<String, Object?> schema) =>
          (schema['properties']! as Map<String, Object?>)['kind']!
              as Map<String, Object?>;

      final point = const PointInputSpec(name: 'at').toJsonSchema();
      expect(point['type'], 'object');
      expect(kindOf(point)['const'], 'point');

      final selection = const SelectionInputSpec(
        name: 'ids',
        description: 'Entities to operate on',
      ).toJsonSchema();
      expect(kindOf(selection)['const'], 'selection');

      final keyword = const KeywordInputSpec(
        name: 'kind',
        options: ['A', 'B'],
      ).toJsonSchema();
      expect(kindOf(keyword)['const'], 'text');
      final keywordValue =
          (keyword['properties']! as Map<String, Object?>)['value']!
              as Map<String, Object?>;
      expect(keywordValue['enum'], ['A', 'B']);

      final number = const NumberInputSpec(
        name: 'n',
        min: 0,
        max: 10,
      ).toJsonSchema();
      expect(kindOf(number)['const'], 'number');
      final numberValue =
          (number['properties']! as Map<String, Object?>)['value']!
              as Map<String, Object?>;
      expect(numberValue['minimum'], 0);

      expect(
        const TextInputSpec(name: 'layer').effectivePrompt,
        'Specify layer:',
      );

      final json = const JsonInputSpec(name: 'payload').toJsonSchema();
      expect(kindOf(json)['const'], 'json');

      final points = const PointRunInputSpec(name: 'points').toJsonSchema();
      expect(kindOf(points)['const'], 'points');

      final text = const TextInputSpec(name: 'cell').toJsonSchema();
      expect(kindOf(text)['const'], 'text');

      final entity = const EntityInputSpec(name: 'id').toJsonSchema();
      expect(kindOf(entity)['const'], 'entity');

      expect(
        const TextInputSpec(name: 'opt', required: false).toString(),
        contains('?'),
      );
    });
  });

  group('CommandResult', () {
    test('status helpers and JSON stay in sync', () {
      expect(const CommandResult.ok(message: 'done').isOk, isTrue);
      expect(const CommandResult.cancelled().isCancelled, isTrue);
      expect(const CommandResult.failed('nope').isFailed, isTrue);
      expect(const CommandResult.ok(data: {'n': 1}).toJson()['data'], {'n': 1});
      expect(const CommandCancelled('stop').toString(), contains('stop'));
    });
  });

  group('CommandRegistry', () {
    CommandDescriptor cmd({
      required String id,
      String title = '',
      List<String> aliases = const [],
      List<CommandParam> params = const [],
      String category = 'Draw',
      String extensionId = '',
      AiExposure ai = AiExposure.tool,
      CommandHandler? handler,
    }) => CommandDescriptor(
      id: id,
      title: title.isEmpty ? id : title,
      aliases: aliases,
      params: params,
      category: category,
      extensionId: extensionId,
      aiExposure: ai,
      handler: handler ?? (_) async => const CommandResult.ok(),
    );

    test('finds by id, alias, title and tool name', () {
      final registry = CommandRegistry()
        ..register(cmd(id: 'draw.line', title: 'Line', aliases: ['l', 'LINE']));
      expect(registry.find('draw.line')?.id, 'draw.line');
      expect(registry.find('L')?.id, 'draw.line');
      expect(registry.find('DRAW.LINE')?.id, 'draw.line');
      expect(registry.find('line')?.id, 'draw.line');
      expect(registry.findByToolName('draw_line')?.id, 'draw.line');
      expect(registry.contains('draw.line'), isTrue);
      expect(registry.length, 1);
    });

    test('refuses an alias that another command already claimed', () {
      final registry = CommandRegistry()
        ..register(cmd(id: 'draw.line', aliases: ['l']));
      expect(
        () => registry.register(cmd(id: 'draw.polyline', aliases: ['L'])),
        throwsA(isA<DuplicateCommandException>()),
      );
    });

    test('refuses a duplicate id and unregisters an extension', () {
      final registry = CommandRegistry();
      registry.register(cmd(id: 'draw.line', extensionId: 'plug'));
      expect(
        () => registry.register(cmd(id: 'draw.line', extensionId: 'other')),
        throwsA(isA<DuplicateCommandException>()),
      );
      expect(registry.unregisterExtension('plug'), 1);
      expect(registry.find('draw.line'), isNull);
    });

    test('search ranks an exact title above a subsequence', () {
      final registry = CommandRegistry()
        ..registerAll([
          cmd(id: 'draw.line', title: 'Line'),
          cmd(id: 'draw.pline', title: 'Polyline'),
          cmd(id: 'edit.lengthen', title: 'Lengthen', category: 'Modify'),
        ]);
      expect(registry.search('line').first.id, 'draw.line');
      expect(registry.search('mod').single.id, 'edit.lengthen');
      expect(registry.search('').length, 3);
      expect(registry.byCategory()['Draw']!.map((c) => c.id), [
        'draw.line',
        'draw.pline',
      ]);
      expect(registry.aiTools(), hasLength(3));
    });

    test('parseCommandLine binds positional tokens to declared params', () {
      final registry = CommandRegistry()
        ..register(
          cmd(
            id: 'draw.line',
            aliases: ['line'],
            params: [
              const PointInputSpec(name: 'start'),
              const PointInputSpec(name: 'end'),
            ],
          ),
        );
      final parsed = registry.parseCommandLine('line 0,0 10,10 leftover')!;
      expect(parsed.isResolved, isTrue);
      expect(parsed.args['start'], '0,0');
      expect(parsed.args['end'], '10,10');
      expect(parsed.extra, ['leftover']);
      expect(parsed.toCommandArgs().point('start'), const Vec2.zero());
      expect(registry.parseCommandLine('nope')!.isResolved, isFalse);
      expect(registry.parseCommandLine('nope')!.descriptor, isNull);
      expect(registry.parseCommandLine('nope')!.verb, 'nope');
      expect(registry.parseCommandLine('nope')!.args, isEmpty);
      expect(registry.parseCommandLine(''), isNull);
      expect(registry.parseCommandLine('   '), isNull);
      expect(registry.parseCommandLine('""'), isNull);
      expect(registry.parseCommandLine('""   ""'), isNull);
      expect(
        registry.parseCommandLine('line start=1,1 end=2,2')!.args['start'],
        '1,1',
      );
    });

    test('run records history and swallows a throwing handler', () async {
      final session = DocumentSession(id: 't', document: CadDocument());
      final registry = CommandRegistry()
        ..register(
          cmd(
            id: 'draw.ok',
            handler: (context) async =>
                CommandResult.ok(message: context.commandId),
          ),
        )
        ..register(
          cmd(id: 'draw.boom', handler: (_) => throw StateError('broken')),
        )
        ..register(
          cmd(
            id: 'draw.stop',
            handler: (_) => throw const CommandCancelled('stop'),
          ),
        );

      CommandContext contextOf(CommandDescriptor descriptor) => CommandContext(
        session: session,
        args: CommandArgs.empty(),
        input: HeadlessCommandInput(
          args: CommandArgs.empty(),
          params: const [],
        ),
        commandId: descriptor.id,
      );

      final ok = await registry.run('draw.ok', contextBuilder: contextOf);
      expect(ok.isOk, isTrue);
      expect(registry.lastCommandId, 'draw.ok');

      final boom = await registry.run('draw.boom', contextBuilder: contextOf);
      expect(boom.isFailed, isTrue);
      expect(boom.message, contains('broken'));

      final stop = await registry.run('draw.stop', contextBuilder: contextOf);
      expect(stop.isCancelled, isTrue);

      expect(
        await registry.run('missing', contextBuilder: contextOf),
        isA<CommandResult>().having((r) => r.isFailed, 'failed', isTrue),
      );
      expect(registry.history, hasLength(3));
      expect(registry.history.first.toJson()['command'], 'draw.ok');
      registry.dispose();
    });

    test('a missing command cannot invent a lookup or an extension unload', () {
      final registry = CommandRegistry()..register(cmd(id: 'draw.line'));

      expect(registry.find('nope'), isNull);
      expect(registry.findByToolName('no_such_tool'), isNull);
      expect(registry.contains('nope'), isFalse);
      expect(registry.search('zzzz-no-such-verb'), isEmpty);
      expect(registry.unregisterExtension('ghost'), 0);
      expect(registry.find('draw.line'), isNotNull);

      registry.dispose();
    });

    test('an empty registry cannot invent a verb from a blank search', () {
      final registry = CommandRegistry();
      expect(registry.search(''), isEmpty);
      expect(registry.search('   '), isEmpty);
      expect(registry.find(''), isNull);
      expect(registry.findByToolName(''), isNull);
    });
  });

  group('CommandInput', () {
    test(
      'answers prompts from the argument map in declaration order',
      () async {
        const params = <CommandParam>[
          PointInputSpec(name: 'start'),
          PointInputSpec(name: 'end'),
          DistanceInputSpec(name: 'len'),
          AngleInputSpec(name: 'rot'),
          NumberInputSpec(name: 'n'),
          IntegerInputSpec(name: 'i'),
          TextInputSpec(name: 'name'),
          KeywordInputSpec(name: 'mode', options: ['center', 'end']),
          ConfirmInputSpec(name: 'ok'),
          SelectionInputSpec(
            name: 'ids',
            description: 'Entities to operate on',
          ),
        ];
        final input = HeadlessCommandInput(
          args: tagged({
            'start': [0, 0],
            'end': {'x': 4, 'y': 0},
            'len': 4,
            'rot': 90,
            'n': 2.5,
            'i': 3,
            'name': 'A',
            'mode': 'ce',
            'ok': true,
            'ids': [1, 2],
          }, params),
          params: params,
        );

        expect(input.isInteractive, isFalse);
        expect(await input.point('s'), const Vec2.zero());
        expect(await input.pointOrNull('e'), const Vec2(4, 0));
        expect(await input.distance('d'), 4);
        expect(await input.angle('a'), 90);
        expect(await input.number('n'), 2.5);
        expect(await input.integer('i'), 3);
        expect(await input.text('t'), 'A');
        expect(await input.keyword('m', ['center', 'end']), 'center');
        expect(await input.confirm('c'), isTrue);
        expect(await input.selection('sel'), [1, 2]);
        input.write('hello');
        expect(input.transcript, ['hello']);
      },
    );

    test('window uses two points and cancel stops a later prompt', () async {
      const params = <CommandParam>[
        PointInputSpec(name: 'a'),
        PointInputSpec(name: 'b'),
      ];
      final input = HeadlessCommandInput(
        args: tagged({
          'a': [0, 0],
          'b': [4, 2],
        }, params),
        params: params,
      );
      expect(await input.window('w'), const Bounds2(0, 0, 4, 2));
      input.cancel();
      expect(input.isCancelled, isTrue);
      expect(
        () => HeadlessCommandInput(
          args: CommandArgs.empty(),
          params: const [PointInputSpec(name: 'at')],
        ).point('at'),
        throwsA(isA<CommandCancelled>()),
      );
    });

    test('pointOrKeyword returns a point, a keyword, or null', () async {
      const params = <CommandParam>[
        PointInputSpec(name: 'start'),
        PointInputSpec(name: 'end'),
        TextInputSpec(name: 'action'),
      ];
      final input = HeadlessCommandInput(
        args: tagged({
          'start': [0, 0],
          'end': [4, 0],
          'action': 'u',
        }, params),
        params: params,
      );
      final first = await input.pointOrKeyword('first');
      expect(first!.point, const Vec2.zero());
      expect(input.lastPick, const Vec2.zero());
      final second = await input.pointOrKeyword(
        'next',
        keywords: const ['Undo', 'Close'],
      );
      expect(second!.point, const Vec2(4, 0));
      final undo = await input.pointOrKeyword(
        'next',
        keywords: const ['Undo', 'Close'],
      );
      expect(undo!.keyword, 'Undo');
      expect(await input.pointOrKeyword('done'), isNull);
    });

    test(
      'a declared point param with no value is a cancelled prompt',
      () async {
        const params = <CommandParam>[
          PointInputSpec(name: 'start'),
          PointInputSpec(name: 'end'),
        ];
        final input = HeadlessCommandInput(
          args: tagged({
            'start': [0, 0],
          }, params),
          params: params,
        );
        expect((await input.pointOrKeyword('start'))!.point, const Vec2.zero());
        await expectLater(
          input.pointOrKeyword('end'),
          throwsA(isA<CommandCancelled>()),
        );
      },
    );

    test('matchKeyword requires a unique prefix', () {
      expect(matchInputKeyword('ce', ['center', 'end']), 'center');
      expect(matchInputKeyword('e', ['end', 'edge']), isNull);
      expect(matchInputKeyword('END', ['end']), 'end');
    });
  });

  group('CommandContext', () {
    test('resolve helpers prefer explicit args over a prompt', () async {
      final session = DocumentSession(id: 't', document: CadDocument());
      session.selection.addAll([7]);
      final context = CommandContext(
        session: session,
        args: tagged(
          {
            'at': [1, 2],
            'n': 3,
            'name': 'X',
            'ids': [9],
          },
          const [
            PointInputSpec(name: 'at'),
            NumberInputSpec(name: 'n'),
            TextInputSpec(name: 'name'),
            SelectionInputSpec(name: 'ids', minCount: 0),
          ],
        ),
        input: HeadlessCommandInput(
          args: CommandArgs.empty(),
          params: const [],
        ),
      );
      expect(await context.resolvePoint('at', 'p'), const Vec2(1, 2));
      expect(await context.resolveNumber('n', 'n'), 3);
      expect(await context.resolveText('name', 't'), 'X');
      expect(await context.resolveSelection('ids', 's'), [9]);
      await expectLater(
        CommandContext(
          session: session,
          args: CommandArgs.empty(),
          input: HeadlessCommandInput(
            args: CommandArgs.empty(),
            params: const [],
          ),
        ).resolveSelection('ids', 's'),
        throwsA(isA<CommandCancelled>()),
      );
    });
  });

  group('CommandDescriptor', () {
    test('tool schema lists required parameters', () {
      final descriptor = CommandDescriptor(
        id: 'draw.line',
        title: 'Line',
        description: 'Draw a segment',
        params: const [
          PointInputSpec(name: 'start'),
          TextInputSpec(name: 'layer', required: false),
        ],
        handler: (_) async => const CommandResult.ok(),
      );
      expect(descriptor.toolName, 'draw_line');
      expect(descriptor.isBuiltIn, isTrue);
      expect(descriptor.toolSchema()['required'], ['start']);
      expect(descriptor.toToolDefinition()['name'], 'draw_line');
      expect(descriptor.toJson()['id'], 'draw.line');
    });
  });
}

CommandArgs tagged(Map<String, Object?> raw, List<CommandParam> params) =>
    CommandArgs(tagCommandArgs(raw, params));
