import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../l10n/l10n.dart';

export '../l10n/l10n.dart';

/// Declares keyboard chords for a built-in command.
///
/// Only implement this when the command has a default keybinding. Commands
/// without a shortcut stay a plain [FanCadCommand].
abstract interface class CommandKeybindings {
  /// Chord specs such as `ctrl+w`, `ctrl+=`, `home`.
  List<String> get keybindings;
}

/// A built-in CAD verb.
///
/// Each operation is one class. [toDescriptor] is the only way it enters
/// [CommandRegistry], so the palette, the command line, plugins and the AI
/// still share one type.
abstract class FanCadCommand {
  const FanCadCommand();

  String get id;
  String get title;
  String get category;
  String get description => '';
  List<String> get aliases => const [];
  List<CommandParam> get params => const [];
  CommandRisk get risk => CommandRisk.edit;

  /// Risk for one call. Override when an argument makes the call worse than
  /// [risk], for example erasing everything first.
  CommandRisk riskFor(Map<String, Object?> args) => risk;
  AiExposure get aiExposure => AiExposure.tool;
  String? get icon => null;
  bool get repeatable => true;

  /// Whether this command can run with no drawing open.
  bool get requiresDrawing => true;

  Future<CommandResult> run(CommandContext context);

  CommandDescriptor toDescriptor() => CommandDescriptor(
    id: id,
    title: title,
    category: category,
    description: description,
    aliases: aliases,
    params: params,
    risk: risk,
    riskOf: riskFor,
    aiExposure: aiExposure,
    icon: icon,
    repeatable: repeatable,
    requiresDrawing: requiresDrawing,
    keybindings: switch (this) {
      final CommandKeybindings keys => keys.keybindings,
      _ => const [],
    },
    handler: run,
  );
}

/// Existing block names for a command prompt.
///
/// The current value comes from the objects the user already selected: when
/// every selected insert points at the same block, that name is marked
/// `current`. It is a hint, not an answer, so the step still waits for Enter.
InputCandidates blockCandidates(
  CommandContext context, {
  bool includeXref = true,
}) => blockCandidatesFor(
  context.document,
  context.selection.ids,
  context.l10n,
  includeXref: includeXref,
);

InputCandidates blockCandidatesFor(
  CadDocument document,
  Iterable<int> selection,
  AppLocalizations l10n, {
  bool includeXref = true,
}) {
  bool usable(BlockRecord block) => includeXref || !block.isXref;
  return InputCandidates(
    emptyLabel: l10n.no_blocks,
    initial: () {
      final current = _selectedBlockName(document, selection);
      if (current == null) return null;
      // An xref is not a valid target for BEDIT, so a selection pointing at one
      // must not prefill the field with a name the list cannot offer.
      final present = document.insertableBlocks.any(
        (block) =>
            usable(block) && block.name.toUpperCase() == current.toUpperCase(),
      );
      return present ? current : null;
    },
    source: () {
      final current = _selectedBlockName(document, selection);
      final blocks = document.insertableBlocks.where(usable).toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return [
        for (final block in blocks)
          InputCandidate(
            value: block.name,
            label: block.name,
            detail: block.isXref ? l10n.block_xref : null,
            current: block.name == current,
          ),
      ];
    },
  );
}

/// Existing layer names, with the layer shared by the selection marked.
InputCandidates layerCandidates(CommandContext context) =>
    layerCandidatesFor(context.document, context.selection.ids, context.l10n);

InputCandidates layerCandidatesFor(
  CadDocument document,
  Iterable<int> selection,
  AppLocalizations l10n,
) => InputCandidates(
  emptyLabel: l10n.no_layers,
  // Only a layer shared by the selection is a safe starting value. Falling
  // back to the current layer would make layer.delete one Enter away.
  initial: () => _selectedLayerName(document, selection),
  source: () {
    final current = _currentLayerName(document, selection);
    final layers = document.layers.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return [
      for (final layer in layers)
        InputCandidate(
          value: layer.name,
          label: layer.name,
          detail: layer.name == document.currentLayer
              ? l10n.current_layer_row_hint
              : null,
          current: layer.name == current,
        ),
    ];
  },
);

/// Existing external references, with a selected one marked.
InputCandidates xrefCandidates(CommandContext context) =>
    xrefCandidatesFor(context.document, context.selection.ids, context.l10n);

InputCandidates xrefCandidatesFor(
  CadDocument document,
  Iterable<int> selection,
  AppLocalizations l10n,
) => InputCandidates(
  emptyLabel: l10n.no_xrefs,
  initial: () => _selectedXrefName(document, selection),
  source: () {
    final current = _selectedXrefName(document, selection);
    final blocks = [
      for (final block in document.blocks.values)
        if (block.isXref) block,
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return [
      for (final block in blocks)
        InputCandidate(
          value: block.name,
          label: block.name,
          current: block.name == current,
        ),
    ];
  },
);

String? _selectedBlockName(CadDocument document, Iterable<int> selection) {
  String? name;
  for (final id in selection) {
    final entity = document.entity(id);
    if (entity is! InsertEntity) continue;
    final block = entity.blockName;
    if (name == null) {
      name = block;
    } else if (name.toUpperCase() != block.toUpperCase()) {
      return null;
    }
  }
  return name;
}

String? _selectedXrefName(CadDocument document, Iterable<int> selection) {
  String? name;
  for (final id in selection) {
    final entity = document.entity(id);
    if (entity is! InsertEntity) continue;
    final block = document.blocks[entity.blockName];
    if (block == null || !block.isXref) continue;
    if (name == null) {
      name = block.name;
    } else if (name.toUpperCase() != block.name.toUpperCase()) {
      return null;
    }
  }
  return name;
}

String _currentLayerName(CadDocument document, Iterable<int> selection) =>
    _selectedLayerName(document, selection) ?? document.currentLayer;

/// The layer shared by every selected object, or null when there is none or
/// the selection spans more than one layer.
String? _selectedLayerName(CadDocument document, Iterable<int> selection) {
  String? name;
  for (final id in selection) {
    final entity = document.entity(id);
    if (entity == null) continue;
    if (name == null) {
      name = entity.props.layer;
    } else if (name != entity.props.layer) {
      return null;
    }
  }
  return name;
}
