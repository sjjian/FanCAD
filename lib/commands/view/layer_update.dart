import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _layers = 'Layers';

/// Updates one layer in a single transaction.
///
/// This replaces the one-property-at-a-time menu edits: the layer editor sends
/// every changed field here, and a rename migrates entity props in the same
/// undo step.
const _spec = CommandSpec(
  id: 'layer.update',
  title: 'Edit Layer',
  category: _layers,
  description:
      'Changes a layer name, colour, linetype, lineweight, visibility, freeze, '
      'lock, transparency or plot flag. Renaming moves every object on the '
      'layer, including block definitions.',
  inputs: [
    InputDecl(kind: InputKind.text, name: 'name', description: 'Layer name'),
    InputDecl(
      kind: InputKind.text,
      name: 'newName',
      description: 'New layer name',
      required: false,
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'color',
      description: 'ACI index or #rrggbb',
      required: false,
    ),
    InputDecl(kind: InputKind.text, name: 'lineType', required: false),
    InputDecl(kind: InputKind.text, name: 'lineWeight', required: false),
    InputDecl(kind: InputKind.confirm, name: 'plottable', required: false),
    InputDecl(kind: InputKind.integer, name: 'transparency', required: false),
    InputDecl(kind: InputKind.confirm, name: 'visible', required: false),
    InputDecl(kind: InputKind.confirm, name: 'frozen', required: false),
    InputDecl(kind: InputKind.confirm, name: 'locked', required: false),
    InputDecl(kind: InputKind.confirm, name: 'makeCurrent', required: false),
  ],
);

class LayerUpdateCommand extends Command {
  const LayerUpdateCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final source = context.document.layer(run.value<String>('name') ?? '');
    if (source == null) {
      return CommandResult.failed(
        'There is no layer named "${run.value<String>('name') ?? ''}".',
      );
    }
    final reserved = _isReservedName(source.name);
    final requestedName = run.value<String>('newName')?.trim() ?? '';
    final newName = requestedName.isEmpty ? source.name : requestedName;
    if (newName != source.name && _hasInvalidCharacters(newName)) {
      return const CommandResult.failed(
        'Layer names cannot contain < > / \\ " : ; ? * | =',
      );
    }
    if (newName != source.name) {
      if (reserved) {
        return CommandResult.failed(
          'Layer "${source.name}" cannot be renamed.',
        );
      }
      if (newName.toLowerCase() == 'model') {
        return const CommandResult.failed('Model is reserved.');
      }
      final clash = context.document.layers.keys.any(
        (name) =>
            name.toLowerCase() == newName.toLowerCase() &&
            name.toLowerCase() != source.name.toLowerCase(),
      );
      if (clash) {
        return CommandResult.failed('Layer "$newName" already exists.');
      }
    }

    final color = run.value<String>('color');
    final lineType = run.value<String>('lineType')?.trim();
    if (lineType != null &&
        lineType.isNotEmpty &&
        !_lineTypeExists(context.document, lineType)) {
      return CommandResult.failed('Unknown linetype "$lineType".');
    }
    final lineWeightRaw = run.value<String>('lineWeight')?.trim();
    final lineWeight = lineWeightRaw == null || lineWeightRaw.isEmpty
        ? null
        : LineWeight.tryParse(lineWeightRaw);
    if (lineWeightRaw != null &&
        lineWeightRaw.isNotEmpty &&
        lineWeight == null) {
      return CommandResult.failed('Unknown lineweight "$lineWeightRaw".');
    }
    final transparency = run.value<int>('transparency');
    if (transparency != null && (transparency < 0 || transparency > 90)) {
      return const CommandResult.failed(
        'Transparency must be between 0 and 90.',
      );
    }
    final visible = run.value<bool>('visible') ?? source.visible;
    final frozen = run.value<bool>('frozen') ?? source.frozen;
    final locked = run.value<bool>('locked') ?? source.locked;
    final plottable = run.value<bool>('plottable') ?? source.plottable;
    final makeCurrent = run.value<bool>('makeCurrent') ?? false;
    final wasCurrent = context.document.currentLayer == source.name;
    if (frozen && (wasCurrent || makeCurrent)) {
      return const CommandResult.failed('A frozen layer cannot be current.');
    }

    final updated = source.copyWith(
      name: newName,
      color: color == null ? source.color : cadColorFromJson(color),
      lineType: lineType == null || lineType.isEmpty
          ? source.lineType
          : lineType,
      lineWeight: lineWeight ?? source.lineWeight,
      visible: visible,
      frozen: frozen,
      locked: locked,
      plottable: plottable,
      transparency: transparency ?? source.transparency,
    );
    final shouldRename = newName != source.name;
    final shouldPut = !_sameProperties(source, updated);
    final shouldSwitch =
        makeCurrent && context.document.currentLayer != newName;
    if (!shouldRename && !shouldPut && !shouldSwitch) {
      return CommandResult.ok(
        message: 'Layer "${source.name}" is unchanged.',
        data: {'name': source.name},
      );
    }

    final committed = context.edit('Edit Layer', (transaction) {
      if (shouldRename) {
        transaction.renameLayer(source.name, newName);
      }
      if (shouldPut) {
        transaction.putLayer(updated);
      }
      if (shouldSwitch) {
        transaction.setCurrentLayer(newName);
      }
    });
    if (committed == null && (shouldRename || shouldPut || shouldSwitch)) {
      return const CommandResult.failed('The layer was not changed.');
    }
    return CommandResult(
      status: CommandStatus.ok,
      message: shouldRename
          ? 'Layer "${source.name}" is now "$newName".'
          : 'Layer "$newName" updated.',
      data: {'name': newName, 'from': source.name},
      transaction: committed,
    );
  }

  static bool _isReservedName(String name) =>
      name == '0' || name.toLowerCase() == 'defpoints';

  static bool _hasInvalidCharacters(String name) =>
      RegExp(r'[<>/\\":;?*|=]').hasMatch(name);

  static bool _lineTypeExists(CadDocument document, String name) {
    final needle = name.toLowerCase();
    if (document.lineTypes.keys.any((it) => it.toLowerCase() == needle)) {
      return true;
    }
    return LineTypeDef.builtins.any((it) => it.name.toLowerCase() == needle);
  }

  static bool _sameProperties(LayerDef a, LayerDef b) =>
      a.color == b.color &&
      a.lineType == b.lineType &&
      a.lineWeight == b.lineWeight &&
      a.visible == b.visible &&
      a.frozen == b.frozen &&
      a.locked == b.locked &&
      a.plottable == b.plottable &&
      a.transparency == b.transparency;
}
