import 'package:fancad_ai/fancad_ai.dart';
import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_ops/fancad_ops.dart';
import 'package:test/test.dart';

void main() {
  test('the wrapper tools describe discovery, not every command', () {
    // Which tools the agent advertises is covered in agent_test.dart. What
    // matters here is that the two wrappers teach list/help/schema/run and
    // never name a single command as a tool of its own.
    expect(fancadLlmTool.parameters['required'], ['action']);
    expect(fancadLlmTool.description, contains(fancadCallExample));
    expect(fancadLlmTool.description, contains('never inside args'));
    expect(fancadLlmTool.description, isNot(contains('skill.read')));
    expect(fancadLlmTool.description, contains('print.export'));
    expect(extensionsLlmTool.description, contains('extensions.list'));
    expect(extensionsLlmTool.description, contains('extensions.doc'));
  });

  test('a dotted path resolves back to the original command', () {
    final registry = CommandRegistry();
    registry.register(
      HandlerCommand(
        spec: CommandSpec(
          id: 'query.summary',
          title: 'Summary',
          inputs: const [],
        ),
        risk: CommandRisk.readOnly,
        handler: (_, _) async => const CommandResult.ok(),
      ),
    );
    expect(commandForPath(registry, 'query.summary')?.id, 'query.summary');
    expect(commandForPath(registry, 'query_summary'), isNull);
  });

  test('highlight ids are collected from the usual argument names', () {
    expect(
      highlightIdsOf({
        'ids': [3, 5],
        'target': 9,
      }),
      [3, 5, 9],
    );
  });

  test('highlight ids accept strings, maps and nested lists, not junk', () {
    expect(
      highlightIdsOf({
        'id': '12',
        'selection': [
          {'id': 3.0},
          'nope',
          [4],
        ],
        'other': true,
      }),
      [12, 3, 4],
    );
  });
}
