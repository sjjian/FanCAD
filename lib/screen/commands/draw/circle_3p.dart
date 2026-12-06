import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../../models/command_session.dart';
import '../declared_inputs.dart';
import '../operation.dart';
import 'shared/circle_preview.dart';

/// CIRCLE 3P: the third pick completes the circle through three points.
class CircleThreePoints extends DeclaredInputsOperation {
  CircleThreePoints();

  @override
  PreviewBuilder? previewFor(
    CanvasContext context,
    CommandSessionModel state,
    InputDecl decl,
  ) {
    if (decl.name != 'third') return null;
    final first = state.values?.value<Vec2>('first');
    final second = state.values?.value<Vec2>('second');
    if (first == null || second == null) return null;
    return (cursor) {
      final circle = circleThrough(first, second, cursor);
      if (circle == null) {
        return [OverlayLine(first, cursor), OverlayLine(second, cursor)];
      }
      return [OverlayArc(center: circle.center, radius: circle.radius)];
    };
  }
}
