import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

/// The xrefs a command names: the argument, the selection, or the only one.
///
/// Never prompts. The screen asks for a name when this returns more than one
/// candidate; the command only sees the resolved blocks.
List<BlockRecord> xrefsFromRun(CommandRun run, CommandContext context) {
  final requested = run.value<String>('name')?.trim() ?? '';
  if (requested.isNotEmpty) {
    final block = xrefNamed(context.document, requested);
    return block == null ? const [] : [block];
  }

  final fromSelection = <String, BlockRecord>{};
  for (final id in context.selection.ids) {
    final entity = context.document.entity(id);
    if (entity is! InsertEntity) continue;
    final block = xrefNamed(context.document, entity.blockName);
    if (block != null) fromSelection[block.name] = block;
  }
  if (fromSelection.isNotEmpty) return fromSelection.values.toList();

  final all = [
    for (final block in context.document.blocks.values)
      if (block.isXref) block,
  ];
  return all.length == 1 ? all : const [];
}

BlockRecord? xrefNamed(CadDocument document, String name) {
  final needle = name.toLowerCase();
  for (final block in document.blocks.values) {
    if (block.isXref && block.name.toLowerCase() == needle) return block;
  }
  return null;
}
