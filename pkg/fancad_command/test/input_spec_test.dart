import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:test/test.dart';

void main() {
  test('a selection filter matches kind and layer', () {
    final line = LineEntity(
      id: 1,
      start: const Vec2(0, 0),
      end: const Vec2(10, 0),
    );
    final text = TextEntity(id: 2, position: const Vec2(0, 0), content: 'A');
    final wall = LineEntity(
      id: 3,
      props: const EntityProps(layer: 'Walls'),
      start: const Vec2(0, 0),
      end: const Vec2(10, 0),
    );

    const byKind = SelectionFilter(kinds: {EntityKind.text});
    expect(byKind.matches(line), isFalse);
    expect(byKind.matches(text), isTrue);

    const byLayer = SelectionFilter(layers: {'Walls'});
    expect(byLayer.matches(line), isFalse);
    expect(byLayer.matches(wall), isTrue);

    expect(const SelectionFilter().matches(text), isTrue);
  });
}
