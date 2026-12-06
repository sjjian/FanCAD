import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _select = 'Select';

/// One property filter behind every selection verb, the way QSELECT works.
///
/// Filters are ANDed. Headless callers must pass at least one filter; the GUI
/// asks for one before it runs the command, and `select.all` stays the way to
/// select everything.
const _spec = CommandSpec(
  id: 'select.query',
  title: 'Quick Select',
  category: _select,
  description:
      'Selects objects matching any combination of layer, kind, colour, '
      'linetype, lineweight and block name. Filters are ANDed. At least one '
      'filter is required; use select.all to select everything.',
  aliases: ['qselect'],
  inputs: [
    InputDecl(
      kind: InputKind.text,
      name: 'layer',
      description: 'Restrict to one layer',
      required: false,
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'kind',
      description: 'Restrict to one entity kind, for example line or circle',
      required: false,
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'color',
      description: 'ACI index, #rrggbb, ByLayer or ByBlock',
      required: false,
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'linetype',
      description: 'Linetype name, ByLayer or ByBlock',
      required: false,
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'lineweight',
      description: 'Millimetres, hundredths, ByLayer, ByBlock or hairline',
      required: false,
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'block',
      description: 'Restrict insert references to one block name',
      required: false,
    ),
  ],
);

class SelectQueryCommand extends Command {
  const SelectQueryCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  CommandRisk get risk => CommandRisk.readOnly;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final layer = _clean(run.value<String>('layer'));
    final kindText = _clean(run.value<String>('kind'));
    final colorText = _clean(run.value<String>('color'));
    final lineTypeText = _clean(run.value<String>('linetype'));
    final weightText = _clean(run.value<String>('lineweight'));
    final blockText = _clean(run.value<String>('block'));

    if (layer == null &&
        kindText == null &&
        colorText == null &&
        lineTypeText == null &&
        weightText == null &&
        blockText == null) {
      return const CommandResult.failed(
        'select.query needs at least one filter. Use select.all to select '
        'everything.',
      );
    }

    if (layer != null && context.document.layer(layer) == null) {
      return CommandResult.failed('There is no layer named "$layer".');
    }

    EntityKind? kind;
    if (kindText != null) {
      kind = _tryEntityKind(kindText);
      if (kind == null) {
        return CommandResult.failed(
          '"$kindText" is not an object type. Use LINE, CIRCLE, ARC, POLYLINE, '
          'INSERT, TEXT, DIMENSION, …',
        );
      }
    }

    CadColor? color;
    if (colorText != null) {
      color = _tryCadColor(colorText);
      if (color == null) {
        return CommandResult.failed(
          '"$colorText" is not a colour. Use 1-255, #rrggbb, ByLayer or '
          'ByBlock.',
        );
      }
    }

    int? weight;
    if (weightText != null) {
      weight = LineWeight.tryParse(weightText);
      if (weight == null) {
        return CommandResult.failed(
          '"$weightText" is not a lineweight. Use 0.25, 25, ByLayer, ByBlock, '
          'Default or hairline.',
        );
      }
    }

    String? blockKey;
    if (blockText != null) {
      blockKey = blockText.toUpperCase();
      final known = context.document.insertableBlocks.any(
        (block) => block.name.toUpperCase() == blockKey,
      );
      if (!known) {
        return CommandResult.failed(
          'There is no insertable block named "$blockText".',
        );
      }
    }

    final lineTypeNeedle = lineTypeText?.toLowerCase();
    final ids = [
      for (final entity in context.document.activeEntities)
        if ((layer == null || entity.props.layer == layer) &&
            (kind == null || entity.kind == kind) &&
            (color == null || entity.props.color == color) &&
            (lineTypeNeedle == null ||
                entity.props.lineType.toLowerCase() == lineTypeNeedle) &&
            (weight == null || entity.props.lineWeight == weight) &&
            (blockKey == null ||
                (entity is InsertEntity &&
                    entity.blockName.toUpperCase() == blockKey)) &&
            context.document.isSelectable(entity))
          entity.id,
    ];
    context.selection.replace(ids);
    return CommandResult.ok(message: '${ids.length} object(s) selected.');
  }
}

String? _clean(String? value) {
  final trimmed = value?.trim();
  return trimmed == null || trimmed.isEmpty ? null : trimmed;
}

EntityKind? _tryEntityKind(String raw) {
  final key = raw.trim().toLowerCase();
  if (key.isEmpty) return null;
  const aliases = {
    'lwpolyline': EntityKind.polyline,
    'pline': EntityKind.polyline,
    'block': EntityKind.insert,
    'blockref': EntityKind.insert,
    'dim': EntityKind.dimension,
    'dtext': EntityKind.text,
    'constructionline': EntityKind.xline,
  };
  if (aliases[key] case final kind?) return kind;
  for (final kind in EntityKind.values) {
    if (kind == EntityKind.unknown) continue;
    if (kind.name == key) return kind;
  }
  return null;
}

/// Same tokens as [edit.changeColor], but unknown text is rejected instead
/// of silently becoming ByLayer.
CadColor? _tryCadColor(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  final lower = trimmed.toLowerCase();
  if (lower == 'bylayer') return const CadColor.byLayer();
  if (lower == 'byblock') return const CadColor.byBlock();
  if (trimmed.startsWith('#')) {
    final hex = trimmed.substring(1);
    if (hex.length != 6) return null;
    final parsed = int.tryParse(hex, radix: 16);
    if (parsed == null) return null;
    return CadColor.rgb(parsed);
  }
  final parsed = int.tryParse(trimmed);
  if (parsed == null || parsed < 1 || parsed > 255) return null;
  return CadColor.indexed(parsed);
}
