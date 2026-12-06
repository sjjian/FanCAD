import '../operation.dart';
import 'paste_block.dart';
import 'paste_clip.dart';

/// Clipboard commands with a placement preview.
final Map<String, CanvasOperationFactory> clipboardOperations = {
  'edit.pasteClip': PasteClipOperation.new,
  'edit.pasteBlock': PasteBlockOperation.new,
};
