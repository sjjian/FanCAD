import 'dart:async';

import 'package:fancad/fancad.dart';
import 'package:fancad_command/host.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:flutter_test/flutter_test.dart';

class _Host implements CommandControllerHost {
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
  final List<String> cancelledTools = [];

  void finish() {
    if (!_result.isCompleted) _result.complete(const CommandResult.ok());
  }

  @override
  CommandRegistry get commandRegistry => registry;

  @override
  CommandServices get commandServices => CommandServices.none;

  @override
  CommandInput createInput({
    required CommandController controller,
    required CommandDescriptor descriptor,
    required DocumentSession session,
    required CommandArgs args,
    required List<CommandParam> params,
  }) => HeadlessCommandInput(args: args, params: params, log: (_) {});

  @override
  void cancelPrompt(String tabId, String reason) {}

  @override
  void cancelTools(String tabId) => cancelledTools.add(tabId);
}

void main() {
  late _Host host;
  late CommandRuntime runtime;
  late DocumentSession session;

  setUp(() {
    host = _Host();
    runtime = CommandRuntime()..bind(host);
    session = DocumentSession(id: 'a', document: CadDocument());
  });

  tearDown(() => runtime.dispose());

  test('caches one controller per tab', () {
    final first = runtime.controllerFor('a');
    expect(runtime.controllerFor('a'), same(first));
    expect(runtime.controllerFor('b'), isNot(same(first)));
    expect(runtime.controllerIfAny('c'), isNull);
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

  test('removeTab disposes its controller and repeat history', () async {
    final descriptor = host.registry.find('test.wait')!;
    final run = runtime.run(descriptor: descriptor, session: session);
    await Future<void>.delayed(Duration.zero);
    host.finish();
    await run;

    final controller = runtime.controllerFor('a');
    runtime.removeTab('a');
    expect(runtime.controllerIfAny('a'), isNull);
    expect(controller.state, isA<CommandIdle>());
  });

  test('cancelTools goes through the bound host', () {
    runtime.cancelTools('a');
    expect(host.cancelledTools, ['a']);
  });
}
