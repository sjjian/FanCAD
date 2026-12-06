import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../../../commands/edit/helpers.dart';
import '../../../models/command_session.dart';
import '../declared_inputs.dart';
import '../operation.dart';

/// POLYGON: the radius pick sizes the regular polygon around its centre.
class PolygonOperation extends DeclaredInputsOperation {
  PolygonOperation();

  @override
  PreviewBuilder? previewFor(
    CanvasContext context,
    CommandSessionModel state,
    InputDecl decl,
  ) {
    if (decl.name != 'radius') return null;
    final center = state.values?.value<Vec2>('center');
    final sides = state.values?.value<int>('sides');
    if (center == null || sides == null || sides < 3) return null;
    return (cursor) {
      final polygon = EditOperations.polygon(
        center: center,
        radius: center.distanceTo(cursor),
        sides: sides,
      );
      return [
        ...editOutline(context.drawing, polygon),
        OverlayLine(center, cursor),
      ];
    };
  }
}
