import 'shared/point_run.dart';

/// SPLINE collects fit or control points before one submit.
class SplineOperation extends PointRunOperation {
  SplineOperation() : super(minClosePoints: 2);
}
