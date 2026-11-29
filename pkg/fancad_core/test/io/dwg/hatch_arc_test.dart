import 'dart:math' as math;

import 'package:fancad_core/src/io/dwg/dwg_reader.dart';
import 'package:test/test.dart';

void main() {
  group('hatchArcSweep', () {
    test('keeps an ordinary span as it is', () {
      expect(hatchArcSweep(0, math.pi / 2), closeTo(math.pi / 2, 1e-12));
      expect(hatchArcSweep(0, -math.pi / 2), closeTo(-math.pi / 2, 1e-12));
    });

    test('takes the short way round when the span crosses the seam', () {
      expect(
        hatchArcSweep(math.pi * 0.9, math.pi * 1.1),
        closeTo(math.pi * 0.2, 1e-12),
      );
      expect(
        hatchArcSweep(-math.pi * 0.9, -math.pi * 1.1),
        closeTo(-math.pi * 0.2, 1e-12),
      );
    });

    test('reduces a full turn to zero and a half turn to pi', () {
      expect(hatchArcSweep(0, math.pi * 2), 0);
      expect(hatchArcSweep(0, -math.pi * 2), 0);
      expect(hatchArcSweep(0, math.pi), math.pi);
      expect(hatchArcSweep(0, -math.pi), math.pi);
    });

    test('terminates on an angle a malformed file decoded as garbage', () {
      final huge = hatchArcSweep(1, -1.2731986429514788e92);
      expect(huge.isFinite, isTrue);
      expect(huge.abs(), lessThanOrEqualTo(math.pi));
      expect(hatchArcSweep(0, double.infinity), 0);
      expect(hatchArcSweep(0, double.negativeInfinity), 0);
      expect(hatchArcSweep(double.nan, 0), 0);
    });
  });
}
