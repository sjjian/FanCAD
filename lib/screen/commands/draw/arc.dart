import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../../../commands/edit/helpers.dart';
import '../../../models/command_session.dart';
import '../declared_inputs.dart';
import '../operation.dart';

/// ARC: start, a point on the arc, then the end.
class ArcOperation extends DeclaredInputsOperation {
  ArcOperation();

  @override
  PreviewBuilder? previewFor(
    CanvasContext context,
    CommandSessionModel state,
    InputDecl decl,
  ) {
    if (decl.name != 'end') return null;
    final start = state.values?.value<Vec2>('start');
    final via = state.values?.value<Vec2>('via');
    if (start == null || via == null) return null;
    return (cursor) {
      final arc = EditOperations.arcThrough(start, via, cursor);
      if (arc == null) {
        return [OverlayLine(start, via), OverlayLine(via, cursor)];
      }
      return editOutline(context.drawing, arc);
    };
  }
}
