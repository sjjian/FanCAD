import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_ops/fancad_ops.dart';
import 'package:test/test.dart';

void main() {
  test('a leftover cancel becomes a failed tool error the model can read', () {
    final operation = operationFromCommand(
      CommandDescriptor(
      spec: CommandSpec(
        id: 'draw.polyline',
        title: 'Polyline',
        description: 'Draws a connected sequence of segments.',
        inputs: const [InputDecl(kind: InputKind.points, name: 'points', required: false)],
      ),
      handler: (_) async => const CommandResult.ok(),
    ),
      (id, args, {tab}) async => const CommandResult.ok(),
    );

    final leftover = encodeOperationResult(
      const CommandResult.cancelled(),
      operation,
    );
    expect(leftover['status'], 'failed');
    expect(
      leftover['error'],
      contains('fancad({action: run, path: draw.polyline, args: {points?}})'),
    );
    expect(leftover['error'], contains('arguments were missing'));
    expect(leftover['error'], isNot(contains('Cancelled')));
    expect(leftover['message'], leftover['error']);

    final explicit = encodeOperationResult(
      const CommandResult.failed(
        'Polyline needs points as [[x, y], [x, y], ...].',
      ),
      operation,
    );
    expect(explicit['status'], 'failed');
    expect(explicit['error'], contains('[[x, y]'));
    expect(explicit['error'], isNot(contains('Cancelled')));
  });

  test('an ok result is handed back verbatim', () {
    final operation = operationFromCommand(
      CommandDescriptor(
      spec: CommandSpec(
        id: 'draw.line',
        title: 'Line',
        inputs: const [],
      ),
      handler: (_) async => const CommandResult.ok(),
    ),
      (id, args, {tab}) async => const CommandResult.ok(),
    );

    final encoded = encodeOperationResult(
      const CommandResult.ok(
        message: 'drew',
        data: {
          'ids': [1, 2],
        },
      ),
      operation,
    );
    expect(encoded['status'], 'ok');
    expect(encoded['message'], 'drew');
    expect(encoded['data'], {
      'ids': [1, 2],
    });
  });
}
