import 'dart:math' as math;

import 'vector.dart';

/// Parses the coordinate, distance and angle text a person types.
///
/// This is the one place that knows AutoCAD's entry syntax, so the command
/// line, the crosshair prompts and the argument decoder cannot drift apart on
/// what `10,20` or `50<30` means.
class CoordinateParser {
  const CoordinateParser._();

  /// Parses [raw] into a drawing point. [base] is the last point, needed for
  /// the relative forms. Returns null when the text is not a coordinate.
  ///
  /// The relative forms (`@10,20`, `@50<30`) need [base] and are therefore a
  /// crosshair affordance: an interactive prompt has a last point to measure
  /// from, a declared argument does not. The absolute forms — `x,y`, `x y`
  /// and `length<degrees` — parse the same everywhere.
  static Vec2? parse(String raw, {Vec2? base}) {
    var text = raw.trim();
    if (text.isEmpty) return null;

    final relative = text.startsWith('@');
    if (relative) text = text.substring(1).trim();
    if (text.isEmpty) return null;

    // Polar: length < angle-in-degrees.
    final polarSplit = text.indexOf('<');
    if (polarSplit > 0) {
      final length = double.tryParse(text.substring(0, polarSplit).trim());
      final degrees = double.tryParse(text.substring(polarSplit + 1).trim());
      if (length == null || degrees == null) return null;
      final offset = Vec2.polar(degrees * math.pi / 180, length);
      if (relative) {
        if (base == null) return null;
        return base + offset;
      }
      return offset;
    }

    final parts = text.split(RegExp('[, ]+'));
    if (parts.length < 2) return null;
    final x = double.tryParse(parts[0].trim());
    final y = double.tryParse(parts[1].trim());
    if (x == null || y == null) return null;
    final point = Vec2(x, y);
    if (!relative) return point;
    if (base == null) return null;
    return base + point;
  }

  /// Parses a distance, accepting a plain number.
  static double? parseDistance(String raw) {
    final value = double.tryParse(raw.trim());
    if (value == null || !value.isFinite) return null;
    return value;
  }

  /// Parses an angle given in degrees, returning radians.
  static double? parseAngle(String raw) {
    var text = raw.trim();
    if (text.startsWith('<')) text = text.substring(1).trim();
    final degrees = double.tryParse(text);
    if (degrees == null || !degrees.isFinite) return null;
    return degrees * math.pi / 180;
  }
}
