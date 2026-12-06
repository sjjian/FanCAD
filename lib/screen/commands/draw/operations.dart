import '../operation.dart';
import 'arc.dart';
import 'circle.dart';
import 'circle_3p.dart';
import 'circle_diameter.dart';
import 'ellipse.dart';
import 'line.dart';
import 'polygon.dart';
import 'polyline.dart';
import 'ray.dart';
import 'rectangle.dart';
import 'spline.dart';
import 'xline.dart';

/// Drawing commands with a canvas gesture of their own.
final Map<String, CanvasOperationFactory> drawOperations = {
  'draw.arc': ArcOperation.new,
  'draw.circle': CircleCenterRadius.new,
  'draw.circle2p': CircleDiameter.new,
  'draw.circle3p': CircleThreePoints.new,
  'draw.ellipse': EllipseOperation.new,
  'draw.line': LineOperation.new,
  'draw.polygon': PolygonOperation.new,
  'draw.polyline': PolylineOperation.new,
  'draw.ray': RayOperation.new,
  'draw.rectangle': RectangleOperation.new,
  'draw.spline': SplineOperation.new,
  'draw.xline': XlineOperation.new,
};
