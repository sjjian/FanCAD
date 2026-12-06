import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../../models/command_session.dart';
import '../declared_inputs.dart';
import '../operation.dart';

/// CIRCLE: pick the centre, then drag the radius.
class CircleCenterRadius extends DeclaredInputsOperation {
  CircleCenterRadius();

  @override
  PreviewBuilder? previewFor(
    CanvasContext context,
    CommandSessionModel state,
    InputDecl decl,
  ) {
    if (decl.name != 'radius') return null;
    final center = state.values?.value<Vec2>('center');
    if (center == null) return null;
    return (cursor) => [
      OverlayArc(center: center, radius: center.distanceTo(cursor)),
      OverlayLine(center, cursor),
    ];
  }
}
