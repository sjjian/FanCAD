import 'shared/point_run.dart';

/// POLYLINE collects its declared points before one submit.
class PolylineOperation extends PointRunOperation {
  PolylineOperation() : super(minClosePoints: 2);
}
