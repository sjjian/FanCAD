import 'package:fancad_command/src/value/input_value.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:test/test.dart';

void main() {
  group('InputValue JSON', () {
    test('every variant carries its kind', () {
      expect(const InputValue.text('WALLS').toJson(), {
        'kind': 'text',
        'value': 'WALLS',
      });
      expect(const InputValue.number(12.5).toJson(), {
        'kind': 'number',
        'value': 12.5,
      });
      expect(const InputValue.boolean(true).toJson(), {
        'kind': 'boolean',
        'value': true,
      });
      expect(const InputValue.point(1, 2).toJson(), {
        'kind': 'point',
        'x': 1.0,
        'y': 2.0,
      });
      expect(const InputValue.points([Vec2(0, 0), Vec2(3, 4)]).toJson(), {
        'kind': 'points',
        'points': [
          [0.0, 0.0],
          [3.0, 4.0],
        ],
      });
      expect(const InputValue.entity(7).toJson(), {'kind': 'entity', 'id': 7});
      expect(const InputValue.selection([1, 2]).toJson(), {
        'kind': 'selection',
        'ids': [1, 2],
      });
      expect(
        const InputValue.json({
          'nested': [1, 2],
        }).toJson(),
        {
          'kind': 'json',
          'value': {
            'nested': [1, 2],
          },
        },
      );
    });

    test('round trips through JSON', () {
      final values = <InputValue>[
        const InputValue.text('WALLS'),
        const InputValue.number(12.5),
        const InputValue.boolean(true),
        const InputValue.point(1, 2),
        const InputValue.points([Vec2(0, 0), Vec2(3, 4)]),
        const InputValue.entity(7),
        const InputValue.selection([1, 2, 3]),
        const InputValue.json({
          'nested': [1, 2],
        }),
      ];
      for (final value in values) {
        final decoded = InputValue.fromJson(value.toJson());
        expect(decoded.toJson(), value.toJson(), reason: '$value');
      }
    });

    test('collection variants compare by value', () {
      expect(
        const InputValue.selection([1, 2]),
        const InputValue.selection([1, 2]),
      );
      expect(
        const InputValue.points([Vec2(0, 0), Vec2(3, 4)]),
        const InputValue.points([Vec2(0, 0), Vec2(3, 4)]),
      );
    });

    test('an unknown kind is rejected', () {
      expect(
        () => InputValue.fromJson(const {'kind': 'nope'}),
        throwsA(anything),
      );
    });
  });
}
