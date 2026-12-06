import '../operation.dart';
import 'circle.dart';
import 'circle_3p.dart';
import 'circle_diameter.dart';
import 'line.dart';
import 'polyline.dart';
import 'spline.dart';

/// Drawing commands with a canvas gesture of their own.
final Map<String, CanvasOperationFactory> drawOperations = {
  'draw.circle': CircleCenterRadius.new,
  'draw.circle2p': CircleDiameter.new,
  'draw.circle3p': CircleThreePoints.new,
  'draw.line': LineOperation.new,
  'draw.polyline': PolylineOperation.new,
  'draw.spline': SplineOperation.new,
};
