import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_ops/fancad_ops.dart';
import 'package:test/test.dart';

void main() {
  late CommandRegistry registry;
  late OperationCatalog catalog;
  late OpsDispatcher dispatcher;
  final ran = <String>[];

  setUp(() {
    ran.clear();
    registry = CommandRegistry()
      ..register(
        HandlerCommand(
          spec: CommandSpec(
            id: 'draw.line',
            title: 'Line',
            category: 'Draw',
            description: 'Draws a segment.',
            aliases: const ['L'],
            inputs: const [
              InputDecl(kind: InputKind.point, name: 'start'),
              InputDecl(kind: InputKind.point, name: 'end'),
            ],
          ),
          handler: (_, _) async => const CommandResult.ok(message: 'drew'),
        ),
      )
      ..register(
        HandlerCommand(
          spec: CommandSpec(
            id: 'query.summary',
            title: 'Summary',
            category: 'Query',
            inputs: const [],
          ),
          risk: CommandRisk.readOnly,
          handler: (_, _) async => const CommandResult.ok(data: {'n': 0}),
        ),
      )
      ..register(
        HandlerCommand(
          spec: CommandSpec(
            id: 'file.open',
            title: 'Open',
            category: 'File',
            inputs: const [InputDecl(kind: InputKind.text, name: 'path')],
          ),
          handler: (_, _) async => const CommandResult.ok(),
        ),
      )
      ..register(
        HandlerCommand(
          spec: CommandSpec(
            id: 'plugins.write',
            title: 'Write Extension File',
            category: 'Extensions',
            inputs: const [],
          ),
          aiExposure: AiExposure.hostOnly,
          handler: (_, _) async => const CommandResult.ok(),
        ),
      );
    catalog = OperationCatalog()
      ..addProvider(
        CommandOperationProvider(
          registry: registry,
          execute: (id, args, {tab}) async {
            ran.add(id);
            return CommandResult.ok(message: id, data: args);
          },
        ),
      )
      ..register(
        Operation(
          id: 'session.supply',
          group: 'session',
          groupTitle: 'Session',
          title: 'Supply',
          description: 'Feed the running command.',
          inputs: const [InputDecl(kind: InputKind.point, name: 'point')],
          risk: CommandRisk.readOnly,
          execute: (args, {tab}) async => {
            'status': 'ok',
            'point': args['point'],
          },
        ),
      );
    dispatcher = OpsDispatcher(catalog);
  });

  test(
    'list without a path returns groups, not every command schema',
    () async {
      final payload = await dispatcher.dispatch(
        const OpsRequest(action: OpsAction.list),
      );
      expect(payload['status'], 'ok');
      final groups = payload['groups'] as List<Object?>;
      expect(
        groups.map((item) => (item as Map)['id']),
        containsAll(['draw', 'file', 'query', 'session']),
      );
      expect(payload.toString(), isNot(contains('start')));
    },
  );

  test('help on a group lists summaries; help on an id is full', () async {
    final group = await dispatcher.dispatch(
      const OpsRequest(action: OpsAction.help, path: 'draw'),
    );
    final ops = group['operations'] as List<Object?>;
    expect(ops, hasLength(1));
    expect((ops.single as Map)['id'], 'draw.line');
    expect(group.toString(), isNot(contains('"required"')));

    final help = await dispatcher.dispatch(
      const OpsRequest(action: OpsAction.help, path: 'draw.line'),
    );
    expect(help['id'], 'draw.line');
    expect(help['aliases'], ['L']);
    expect(help['params'], isNotEmpty);
  });

  test('schema returns the command parameter object', () async {
    final payload = await dispatcher.dispatch(
      const OpsRequest(action: OpsAction.schema, path: 'draw.line'),
    );
    final schema = payload['schema'] as Map<String, Object?>;
    expect(schema['required'], ['start', 'end']);
  });

  test('run forwards args to the injected executor', () async {
    final payload = await dispatcher.dispatch(
      const OpsRequest(
        action: OpsAction.run,
        path: 'draw.line',
        args: {
          'start': [0, 0],
          'end': [1, 0],
        },
      ),
    );
    expect(ran, ['draw.line']);
    expect(payload['status'], 'ok');
    expect(payload['message'], 'draw.line');
  });

  test(
    'file commands and host tools appear; hostOnly stays out and aliases resolve',
    () async {
      expect(catalog.find('file.open'), isNotNull);
      expect(catalog.find('plugins.write'), isNull);
      expect(catalog.find('L')?.id, 'draw.line');
      expect(catalog.find('draw_line'), isNull);

      final supply = await dispatcher.dispatch(
        const OpsRequest(
          action: OpsAction.run,
          path: 'session.supply',
          args: {
            'point': [1, 2],
          },
        ),
      );
      expect(supply['point'], [1, 2]);
    },
  );

  test('unknown path lists known groups', () async {
    final payload = await dispatcher.dispatch(
      const OpsRequest(action: OpsAction.run, path: 'nope'),
    );
    expect(payload['status'], 'failed');
    expect(payload['error'], contains('Known groups'));
  });

  test(
    'a leftover cancel becomes a failed run the caller can correct',
    () async {
      catalog.register(
        operationFromCommand(
          HandlerCommand(
            spec: CommandSpec(
              id: 'draw.polyline',
              title: 'Polyline',
              description: 'Draws a connected sequence of segments.',
              inputs: const [
                InputDecl(
                  kind: InputKind.points,
                  name: 'points',
                  required: false,
                ),
              ],
            ),
            handler: (_, _) async => const CommandResult.ok(),
          ),
          (id, args, {tab}) async => const CommandResult.cancelled(),
        ),
      );
      final payload = await dispatcher.dispatch(
        const OpsRequest(action: OpsAction.run, path: 'draw.polyline'),
      );
      expect(payload['status'], 'failed');
      expect(
        payload['error'],
        contains('fancad({action: run, path: draw.polyline'),
      );
      expect(payload['error'], isNot(contains('Cancelled')));
    },
  );

  test('run forwards tab to the injected executor', () async {
    String? seen;
    catalog = OperationCatalog()
      ..addProvider(
        CommandOperationProvider(
          registry: registry,
          execute: (id, args, {tab}) async {
            seen = tab;
            ran.add(id);
            return CommandResult.ok(message: id, data: args);
          },
        ),
      );
    dispatcher = OpsDispatcher(catalog);

    await dispatcher.dispatch(
      const OpsRequest(action: OpsAction.run, path: 'query.summary', tab: '2'),
    );
    expect(seen, '2');
    expect(ran, ['query.summary']);
  });
}
