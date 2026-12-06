import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../../models/command_session.dart';
import '../operation.dart';
import 'shared/transform.dart';

/// STRETCH shows the crossing window and then the displaced selection.
class StretchOperation extends TransformPreviewOperation {
  StretchOperation();

  @override
  PreviewBuilder? previewFor(
    CanvasContext context,
    CommandSessionModel state,
    InputDecl decl,
  ) {
    if (decl.name == 'corner2') {
      final first = state.values?.value<Vec2>('corner1');
      if (first == null) return null;
      return (cursor) => [OverlayRect(first, cursor, crossing: true)];
    }
    return super.previewFor(context, state, decl);
  }
}
