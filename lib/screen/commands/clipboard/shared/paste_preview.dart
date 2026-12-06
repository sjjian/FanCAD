import 'package:fancad_core/fancad_core.dart';

import '../../../../commands/clipboard/capture.dart';
import '../../operation.dart';

/// The clipboard geometry following the insertion point.
PreviewBuilder? pastePreview(CanvasContext context) {
  final clip = context.clipboard.clip;
  if (clip == null || clip.isEmpty) return null;
  final shapes = pastePreviewShapes(clip);
  final base = clip.basePoint;
  return (cursor) => [
    for (final shape in shapes) shape.translated(cursor - base),
  ];
}
