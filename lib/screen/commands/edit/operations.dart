import '../operation.dart';
import 'copy.dart';
import 'move.dart';
import 'stretch.dart';

/// Modify commands that preview the transformed objects.
final Map<String, CanvasOperationFactory> editOperations = {
  'edit.move': MoveOperation.new,
  'edit.copy': CopyOperation.new,
  'edit.stretch': StretchOperation.new,
};
