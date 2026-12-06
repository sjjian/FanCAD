import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../../../models/command_session.dart';
import '../declared_inputs.dart';
import '../operation.dart';
import 'shared/line_through.dart';

/// XLINE: the second pick sets the direction, which extends both ways.
class XlineOperation extends DeclaredInputsOperation {
  XlineOperation();

  @override
  PreviewBuilder? previewFor(
    CanvasContext context,
    CommandSessionModel state,
    InputDecl decl,
  ) {
    if (decl.name != 'through') return null;
    final origin = state.values?.value<Vec2>('origin');
    if (origin == null) return null;
    return lineThrough(context, origin, bothWays: true);
  }
}
