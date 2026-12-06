import 'package:fancad/commands/draw/circle.dart';
import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:flutter_test/flutter_test.dart';

/// A context with no host services and no interactive input: exactly what a
/// tool call has. The chain must not need anything else.
CommandContext _context(DocumentSession session) =>
    CommandContext(session: session, args: const {});

DocumentSession _session() => DocumentSession(id: 't', document: CadDocument());

void main() {
  group('CommandChain', () {
    test('adds values and runs without any interaction host', () async {
      final session = _session();
      const command = DrawCircleCommand();

      final result = await command
          .chain(_context(session))
          .add(const Vec2(1, 2))
          .add(10)
          .run();

      expect(result.status, CommandStatus.ok, reason: result.message);
      final circle = session.document.entities.single as CircleEntity;
      expect(circle.center, const Vec2(1, 2));
      expect(circle.radius, 10);
    });

    test('next and anchor follow the declaration and the last answer', () {
      final session = _session();
      final chain = const DrawCircleCommand()
          .chain(_context(session))
          .add(const Vec2(3, 4));

      expect(chain.next?.name, 'radius');
      expect(chain.anchor, const Vec2(3, 4));
      expect(chain.isComplete, isFalse);
    });

    test('running an incomplete chain reports the missing value', () async {
      final session = _session();
      final chain = const DrawCircleCommand()
          .chain(_context(session))
          .add(const Vec2(0, 0));

      final result = await chain.run();

      expect(result.status, CommandStatus.failed);
      expect(result.message, contains('radius'));
      expect(session.document.entityCount, 0);
    });

    test('a text token decodes like any other entry point', () async {
      final session = _session();
      final result = await const DrawCircleCommand()
          .chain(_context(session))
          .add('0,0')
          .add('10')
          .run();

      expect(result.status, CommandStatus.ok, reason: result.message);
      expect((session.document.entities.single as CircleEntity).radius, 10);
    });

    test('a rejected value leaves the chain where it was', () {
      final session = _session();
      final chain = const DrawCircleCommand().chain(_context(session));

      expect(() => chain.add('not a point'), throwsA(isA<InputRejected>()));
      expect(chain.next?.name, 'center');
    });

    test('the declaration is the schema the model sees', () {
      final params = const DrawCircleCommand().toDescriptor().inputs;

      expect(params.map((param) => param.name), ['center', 'radius']);
      expect(params.map((param) => param.kind.name), ['point', 'distance']);
      expect(params.first.description, 'Centre of the circle');
      expect(params.last.description, 'Radius in drawing units');
    });
  });
}
