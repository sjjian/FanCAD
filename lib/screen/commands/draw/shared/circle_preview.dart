import 'package:fancad_core/fancad_core.dart';

/// The circle through three points, or null when they are collinear.
({Vec2 center, double radius})? circleThrough(Vec2 a, Vec2 b, Vec2 c) {
  final determinant =
      2 * (a.x * (b.y - c.y) + b.x * (c.y - a.y) + c.x * (a.y - b.y));
  if (determinant.abs() < 1e-9) return null;
  final a2 = a.x * a.x + a.y * a.y;
  final b2 = b.x * b.x + b.y * b.y;
  final c2 = c.x * c.x + c.y * c.y;
  final center = Vec2(
    (a2 * (b.y - c.y) + b2 * (c.y - a.y) + c2 * (a.y - b.y)) / determinant,
    (a2 * (c.x - b.x) + b2 * (a.x - c.x) + c2 * (b.x - a.x)) / determinant,
  );
  return (center: center, radius: center.distanceTo(a));
}
