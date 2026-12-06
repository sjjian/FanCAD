import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../../../commands/edit/helpers.dart';
import '../../../../models/command_session.dart';
import '../../declared_inputs.dart';
import '../../operation.dart';

/// Shows the selected objects translated from the base point to the cursor.
///
/// MOVE, COPY and STRETCH all ask for `from` then `to`; the only difference is
/// what the command does after the second pick.
class TransformPreviewOperation extends DeclaredInputsOperation {
  TransformPreviewOperation();

  @override
  PreviewBuilder? previewFor(
    CanvasContext context,
    CommandSessionModel state,
    InputDecl decl,
  ) {
    if (decl.name != 'to') return super.previewFor(context, state, decl);
    final from = state.values?.value<Vec2>('from');
    final ids = state.values?.value<List<int>>('ids') ?? const <int>[];
    if (from == null || ids.isEmpty) {
      return super.previewFor(context, state, decl);
    }
    final ghosts = <OverlayShape>[];
    for (final id in ids) {
      final entity = context.drawing.entity(id);
      if (entity != null) {
        ghosts.addAll(editOutline(context.drawing, entity));
      }
    }
    if (ghosts.isEmpty) return super.previewFor(context, state, decl);
    return (cursor) {
      final delta = cursor - from;
      return [
        for (final shape in ghosts) shape.translated(delta),
        OverlayLine(from, cursor),
      ];
    };
  }
}
