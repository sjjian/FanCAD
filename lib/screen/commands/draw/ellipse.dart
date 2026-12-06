import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../../../commands/edit/helpers.dart';
import '../../../models/command_session.dart';
import '../declared_inputs.dart';
import '../operation.dart';

/// ELLIPSE: one axis endpoint, then the distance to the other axis.
class EllipseOperation extends DeclaredInputsOperation {
  EllipseOperation();

  @override
  PreviewBuilder? previewFor(
    CanvasContext context,
    CommandSessionModel state,
    InputDecl decl,
  ) {
    if (decl.name != 'otherRadius') return null;
    final center = state.values?.value<Vec2>('center');
    final axisEnd = state.values?.value<Vec2>('axisEnd');
    if (center == null || axisEnd == null) return null;
    return (cursor) {
      final ellipse = EditOperations.ellipse(
        center: center,
        axisEnd: axisEnd,
        otherRadius: center.distanceTo(cursor),
      );
      if (ellipse == null) return [OverlayLine(center, cursor)];
      return editOutline(context.drawing, ellipse);
    };
  }
}
