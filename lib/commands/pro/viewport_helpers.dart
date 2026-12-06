import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

LayerDef? layerNamed(CadDocument document, String name) {
  final needle = name.toLowerCase();
  for (final layer in document.layers.values) {
    if (layer.name.toLowerCase() == needle) return layer;
  }
  return null;
}

bool sameLayerNames(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  final left = {for (final name in a) name.toLowerCase()};
  final right = {for (final name in b) name.toLowerCase()};
  return left.length == right.length && left.containsAll(right);
}

/// The caller's viewport index, the live selection, or the only viewport.
int? viewportIndexFrom(CommandRun run, CommandContext context, Layout layout) {
  final requested = run.value<int>('index');
  if (requested != null) {
    return requested >= 0 && requested < layout.viewports.length
        ? requested
        : null;
  }
  final selected = context.selection.viewportIndices;
  if (selected.length == 1 &&
      selected.single >= 0 &&
      selected.single < layout.viewports.length) {
    return selected.single;
  }
  if (layout.viewports.length == 1) return 0;
  return null;
}
