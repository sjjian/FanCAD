import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a tagged integer reaches an int', () {
    final value = decodeInputValue({
      'kind': 'number',
      'value': 2,
    }, const InputDecl(kind: InputKind.integer, name: 'limit'));

    expect(value, isA<int>());
    expect(value, 2);
  });

  test('a tagged json value unwraps its payload', () {
    final value = decodeInputValue({
      'kind': 'json',
      'value': {'a': 1},
    }, const InputDecl(kind: InputKind.json, name: 'attributes'));

    expect(value, {'a': 1});
  });

  test('a plain json map with a kind key is kept', () {
    final value = decodeInputValue({
      'kind': 'custom',
      'a': 1,
    }, const InputDecl(kind: InputKind.json, name: 'attributes'));

    expect(value, {'kind': 'custom', 'a': 1});
  });

  test('a tagged points array becomes Vec2 points', () {
    final value = decodeInputValue({
      'kind': 'points',
      'points': [
        [0, 0],
        [10, 0],
      ],
    }, const InputDecl(kind: InputKind.points, name: 'destinations'));

    expect(value, [Vec2.zero(), const Vec2(10, 0)]);
  });
}
