import 'shared/point_run.dart';

/// LINE keeps its point loop local until the run finishes.
class LineOperation extends PointRunOperation {
  LineOperation() : super(minClosePoints: 3);
}
