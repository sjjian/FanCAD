import 'dart:async';

import 'package:fancad/fancad.dart';
import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late CommandRegistry registry;
  late CommandRuns runtime;
  late DocumentSession session;
  late Completer<CommandResult> result;

  setUp(() {
    registry = CommandRegistry();
    result = Completer<CommandResult>();
    registry.register(
      CommandDescriptor(
        spec: const CommandSpec(id: 'test.wait', title: 'Wait', inputs: []),
        handler: (_) => result.future,
      ),
    );
    runtime = CommandRuns()
      ..bind(
        registry: registry,
        services: CommandServices.none,
        presenter: (_) {},
      );
    session = DocumentSession(id: 'a', document: CadDocument());
  });

  tearDown(() => runtime.dispose());

  test('caches one run per tab', () {
    final first = runtime.runFor('a');
    expect(runtime.runFor('a'), same(first));
    expect(runtime.runFor('b'), isNot(same(first)));
    expect(runtime.runIfAny('c'), isNull);
  });

  test('reports the running command until it finishes', () async {
    final descriptor = registry.find('test.wait')!;
    final run = runtime.run(descriptor: descriptor, session: session);
    await Future<void>.delayed(Duration.zero);

    expect(runtime.runningFor('a'), 'test.wait');
    expect(runtime.runningFor('b'), isNull);

    result.complete(const CommandResult.ok());
    final done = await run;
    expect(done.isOk, isTrue);
    expect(runtime.runningFor('a'), isNull);
    expect(runtime.lastCommandFor('a'), 'test.wait');
  });

  test('removeTab disposes its run and repeat history', () async {
    final descriptor = registry.find('test.wait')!;
    final pending = runtime.run(descriptor: descriptor, session: session);
    await Future<void>.delayed(Duration.zero);
    result.complete(const CommandResult.ok());
    await pending;

    final run = runtime.runFor('a');
    runtime.removeTab('a');
    expect(runtime.runIfAny('a'), isNull);
    expect(run.state, isA<CommandIdle>());
  });
}
