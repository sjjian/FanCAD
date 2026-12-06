import 'dart:math' as math;

import 'package:fancad_core/fancad_core.dart';

import '../../operation.dart';

/// The line a RAY or XLINE preview draws at the cursor.
///
/// Both commands take an origin and a point the line passes through. The
/// difference is only how far the preview extends: a ray one way, a
/// construction line both ways.
PreviewBuilder lineThrough(
  CanvasContext context,
  Vec2 origin, {
  required bool bothWays,
}) {
  final bounds = context.tools.viewport.visibleBounds;
  final reach = math.max(bounds.width, bounds.height) * 2;
  return (cursor) {
    final delta = cursor - origin;
    final length = delta.length;
    if (length < 1e-12) return [OverlayPoint(cursor)];
    final step = delta.normalized() * math.max(reach, length);
    return [
      OverlayLine(
        origin - (bothWays ? step : const Vec2.zero()),
        origin + step,
      ),
      OverlayPoint(origin),
    ];
  };
}
