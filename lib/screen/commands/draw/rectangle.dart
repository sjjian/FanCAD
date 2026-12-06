import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../../models/command_session.dart';
import '../declared_inputs.dart';
import '../operation.dart';

/// RECTANGLE: the opposite corner drags out the rectangle.
class RectangleOperation extends DeclaredInputsOperation {
  RectangleOperation();

  @override
  PreviewBuilder? previewFor(
    CanvasContext context,
    CommandSessionModel state,
    InputDecl decl,
  ) {
    if (decl.name != 'corner2') return null;
    final first = state.values?.value<Vec2>('corner1');
    if (first == null) return null;
    return (cursor) => [OverlayRect(first, cursor)];
  }
}
