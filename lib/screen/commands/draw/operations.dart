import '../operation.dart';
import 'line.dart';
import 'polyline.dart';
import 'spline.dart';

/// Commands whose gesture is a local point run the declarations cannot express.
///
/// Everything else, including previews, is driven by `CommandSpec.inputs` and
/// `CommandDefinition.preview`; only the loop that keeps collecting points
/// before one submit needs an operation of its own.
final Map<String, CanvasOperationFactory> drawOperations = {
  'draw.line': LineOperation.new,
  'draw.polyline': PolylineOperation.new,
  'draw.spline': SplineOperation.new,
};
