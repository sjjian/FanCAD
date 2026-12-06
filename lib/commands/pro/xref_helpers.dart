import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command_base.dart';

List<BlockRecord> xrefsFromContext(CommandContext context) {
  final requested = context.args.text('name')?.trim() ?? '';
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

/// Like [xrefsFromContext], but asks for one by name when the drawing has
/// several and none is selected.
Future<List<BlockRecord>> xrefsForPrompt(CommandContext context) async {
  final direct = xrefsFromContext(context);
  if (direct.isNotEmpty) return direct;
  if (!context.input.isInteractive) return const [];
  final any = context.document.blocks.values.any((block) => block.isXref);
  if (!any) return const [];
  final requested = (await context.resolveText(
    'name',
    context.commandPrompt('XREF', context.l10n.prompt_select_xref),
    nameMode: InputNameMode.existing,
    candidates: xrefCandidates(context),
    validator: (raw) => xrefNamed(context.document, raw) == null
        ? InputValidation.reject(context.l10n.xref_missing(raw))
        : InputValidation.accept(raw),
  )).trim();
  final block = xrefNamed(context.document, requested);
  return block == null ? const [] : [block];
}

BlockRecord? xrefNamed(CadDocument document, String name) {
  final needle = name.toLowerCase();
  for (final block in document.blocks.values) {
    if (block.isXref && block.name.toLowerCase() == needle) return block;
  }
  return null;
}
