import 'dart:async';

import 'package:fancad/fancad.dart';
import 'package:fancad_command/host.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:flutter_test/flutter_test.dart';

class _Host implements CommandRunHost {
  _Host() {
    registry.register(
      CommandDescriptor(
        id: 'test.wait',
        title: 'Wait',
        handler: (_) => _result.future,
      ),
    );
  }

  final CommandRegistry registry = CommandRegistry();
  final Completer<CommandResult> _result = Completer<CommandResult>();

  void finish() {
    if (!_result.isCompleted) _result.complete(const CommandResult.ok());
  }

  @override
  CommandRegistry get commandRegistry => registry;

  @override
  CommandServices get commandServices => CommandServices.none;

  @override
  CommandInput createInput({
    required CommandRun run,
    required CommandDescriptor descriptor,
    required DocumentSession session,
    required CommandArgs args,
    required List<CommandParam> params,
  }) => HeadlessCommandInput(args: args, params: params, log: (_) {});
}

void main() {
  late _Host host;
  late CommandRuns runtime;
  late DocumentSession session;

  setUp(() {
    host = _Host();
    runtime = CommandRuns()..bind(host);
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
    final descriptor = host.registry.find('test.wait')!;
    final run = runtime.run(descriptor: descriptor, session: session);
    await Future<void>.delayed(Duration.zero);

    expect(runtime.runningFor('a'), 'test.wait');
    expect(runtime.runningFor('b'), isNull);

    host.finish();
    final result = await run;
    expect(result.isOk, isTrue);
    expect(runtime.runningFor('a'), isNull);
    expect(runtime.lastCommandFor('a'), 'test.wait');
  });

  test('removeTab disposes its run and repeat history', () async {
    final descriptor = host.registry.find('test.wait')!;
    final pending = runtime.run(descriptor: descriptor, session: session);
    await Future<void>.delayed(Duration.zero);
    host.finish();
    await pending;

    final run = runtime.runFor('a');
    runtime.removeTab('a');
    expect(runtime.runIfAny('a'), isNull);
    expect(run.state, isA<CommandIdle>());
  });
}
