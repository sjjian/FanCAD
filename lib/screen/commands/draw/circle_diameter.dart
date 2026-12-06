import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../../models/command_session.dart';
import '../declared_inputs.dart';
import '../operation.dart';

/// CIRCLE 2P: two picks are the ends of a diameter.
class CircleDiameter extends DeclaredInputsOperation {
  CircleDiameter();

  @override
  PreviewBuilder? previewFor(
    CanvasContext context,
    CommandSessionModel state,
    InputDecl decl,
  ) {
    if (decl.name != 'second') return null;
    final first = state.values?.value<Vec2>('first');
    if (first == null) return null;
    return (cursor) {
      final center = Vec2((first.x + cursor.x) / 2, (first.y + cursor.y) / 2);
      return [
        OverlayArc(center: center, radius: first.distanceTo(cursor) / 2),
        OverlayLine(first, cursor),
      ];
    };
  }
}
