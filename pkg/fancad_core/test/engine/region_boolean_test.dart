import 'package:fancad_core/src/core.dart';
import 'package:test/test.dart';

void main() {
  RegionGeometry square(double x0, double y0, double x1, double y1) =>
      RegionGeometry.fromLoops([
        RegionLoop([
          RegionLine(start: Vec2(x0, y0), end: Vec2(x1, y0)),
          RegionLine(start: Vec2(x1, y0), end: Vec2(x1, y1)),
          RegionLine(start: Vec2(x1, y1), end: Vec2(x0, y1)),
          RegionLine(start: Vec2(x0, y1), end: Vec2(x0, y0)),
        ]),
      ]);

  const boolean = ClipperRegionBoolean();

  test('union, intersect, subtract and xor of overlapping squares', () {
    final a = square(0, 0, 10, 10);
    final b = square(5, 5, 15, 15);
    expect(
      boolean.apply(RegionOp.union, [a, b]).signedArea,
      closeTo(175, 0.01),
    );
    expect(
      boolean.apply(RegionOp.intersect, [a, b]).signedArea,
      closeTo(25, 0.01),
    );
    expect(
      boolean.apply(RegionOp.subtract, [a, b]).signedArea,
      closeTo(75, 0.01),
    );
    expect(boolean.apply(RegionOp.xor, [a, b]).signedArea, closeTo(150, 0.01));
  });

  test('a boolean result is marked approximated', () {
    final result = boolean.apply(RegionOp.union, [
      square(0, 0, 10, 10),
      square(5, 5, 15, 15),
    ]);
    expect(result.approximated, isTrue);
    expect(result.components, isNotEmpty);
  });

  test('disjoint squares stay two components in one result', () {
    final result = boolean.apply(RegionOp.union, [
      square(0, 0, 10, 10),
      square(20, 0, 30, 10),
    ]);
    expect(result.components, hasLength(2));
    expect(result.signedArea, closeTo(200, 0.01));
  });

  test('intersect and xor fold three operands pairwise', () {
    final a = square(0, 0, 10, 10);
    final b = square(2, 2, 8, 8);
    final c = square(4, 4, 6, 6);

    // A ∩ (B ∪ C) would still be 36 because C is inside B; A ∩ B ∩ C is 4.
    expect(
      boolean.apply(RegionOp.intersect, [a, b, c]).signedArea,
      closeTo(4, 0.01),
    );
    // A xor (B ∪ C) is 64; A xor B xor C adds the inner square back.
    expect(
      boolean.apply(RegionOp.xor, [a, b, c]).signedArea,
      closeTo(68, 0.01),
    );
  });
}
