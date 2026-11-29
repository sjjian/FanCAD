import 'package:fancad_core/src/model/document/draw_order.dart';
import 'package:test/test.dart';

void main() {
  test('an empty table leaves the natural order alone', () {
    expect(orderByDrawOrder([3, 1, 2], const {}, naturalKey: (id) => id), [
      3,
      1,
      2,
    ]);
  });

  test('sort keys put the named entities in ascending order', () {
    // Entity 3 moved to the front, entity 1 to the back; 2 keeps its own id.
    final ordered = orderByDrawOrder(
      [1, 2, 3],
      {1: 90, 3: 1},
      naturalKey: (id) => id,
    );
    expect(ordered, [3, 2, 1]);
  });

  test(
    'entities outside the table keep their own key, not the block index',
    () {
      // Handles: 10 and 30 are named, 20 is not. 20 keeps handle 20, so it
      // lands between the two named entities.
      final ordered = orderByDrawOrder(
        [10, 20, 30],
        {10: 5, 30: 25},
        naturalKey: (id) => id,
      );
      expect(ordered, [10, 20, 30]);
    },
  );

  test('a tie keeps the earlier entity first', () {
    final ordered = orderByDrawOrder(
      [7, 8, 9],
      {7: 50, 8: 50, 9: 10},
      naturalKey: (id) => id,
    );
    expect(ordered, [9, 7, 8]);
  });

  test('the input list is not mutated', () {
    final ids = [3, 2, 1];
    orderByDrawOrder(ids, {3: 1}, naturalKey: (id) => id);
    expect(ids, [3, 2, 1]);
  });
}
