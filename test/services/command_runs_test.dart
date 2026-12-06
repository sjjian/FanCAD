import 'package:fancad/fancad.dart';
import 'package:fancad/models/command_session.dart';
import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late CommandRegistry registry;
  late CommandRuns runtime;
  late DocumentSession session;

  final wait = HandlerCommand(
    spec: CommandSpec(
      id: 'test.wait',
      title: 'Wait',
      inputs: [InputDecl(kind: InputKind.text, name: 'value')],
    ),
    handler: (_) async => const CommandResult.ok(),
  );

  setUp(() {
    registry = CommandRegistry();
    registry.register(wait);
    runtime = CommandRuns()
      ..bind(
        registry: registry,
        services: CommandServices.none,
        write: (_) {},
      );
    session = DocumentSession(id: 'a', document: CadDocument());
  });

  tearDown(() => runtime.dispose());

  test('creates one session per tab and publishes the current input', () async {
    final result = runtime.run(
      definition: wait,
      session: session,
      interactive: true,
    );
    await Future<void>.delayed(Duration.zero);

    final first = runtime.sessionIfAny('a');
    expect(first, isNotNull);
    expect(first!.current?.name, 'value');
    expect(runtime.runningFor('a'), 'test.wait');
    expect(runtime.runningFor('b'), isNull);
    expect(runtime.stateFor('a').phase, CommandSessionPhase.collecting);

    await first.add('done');
    final done = await result;
    expect(done.isOk, isTrue);
    expect(runtime.runningFor('a'), isNull);
    expect(runtime.lastCommandFor('a'), 'test.wait');
    expect(runtime.stateFor('a').phase, CommandSessionPhase.done);
  });

  test('a headless run with a missing value fails instead of hanging', () async {
    final result = await runtime.run(
      definition: wait,
      session: session,
      interactive: false,
    );
    expect(result.isFailed, isTrue);
    expect(result.message, contains('value'));
    expect(runtime.runningFor('a'), isNull);
  });

  test('removeTab drops its session and repeat history', () async {
    final pending = runtime.run(
      definition: wait,
      session: session,
      interactive: true,
    );
    await Future<void>.delayed(Duration.zero);
    runtime.removeTab('a');
    final result = await pending;
    expect(result.isCancelled, isTrue);
    expect(runtime.sessionIfAny('a'), isNull);
    expect(runtime.lastCommandFor('a'), isNull);
  });
}


