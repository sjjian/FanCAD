import 'declared_inputs.dart';
import 'draw/operations.dart';
import 'operation.dart';

/// Command ids whose canvas gesture differs from the declared inputs.
///
/// A command without an entry still works: [createCanvasOperation] returns the
/// generic [DeclaredInputsOperation], which walks `CommandSpec.inputs` and asks
/// the command itself for each step's preview. The map is the single place that
/// names commands from the screen layer; the command package never sees it.
final Map<String, CanvasOperationFactory> canvasOperations = {
  ...drawOperations,
};

CanvasOperation createCanvasOperation(String? commandId) {
  final factory = commandId == null ? null : canvasOperations[commandId];
  return factory?.call() ?? DeclaredInputsOperation();
}
