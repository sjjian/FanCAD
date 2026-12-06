import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../../models/command_session.dart';
import '../declared_inputs.dart';
import '../operation.dart';
import 'shared/paste_preview.dart';

/// PASTECLIP: the clipboard follows the insertion point.
class PasteClipOperation extends DeclaredInputsOperation {
  PasteClipOperation();

  @override
  PreviewBuilder? previewFor(
    CanvasContext context,
    CommandSessionModel state,
    InputDecl decl,
  ) {
    if (decl.name != 'to') return null;
    return pastePreview(context);
  }
}
