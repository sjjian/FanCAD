import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _layers = 'Layers';

const _spec = CommandSpec(
  id: 'layer.new',
  title: 'New Layer',
  category: _layers,
  description:
      'Creates a layer with the given properties and, by default, makes it '
      'current.',
  inputs: [
    InputDecl(kind: InputKind.text, name: 'name'),
    InputDecl(
      kind: InputKind.text,
      name: 'color',
      description: 'ACI index or #rrggbb',
      required: false,
      defaultValue: '7',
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

class LayerNewCommand extends Command {
  const LayerNewCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final name = run.value<String>('name')?.trim() ?? '';
    if (name.isEmpty) {
      return const CommandResult.failed('A layer needs a name.');
    }
    if (RegExp(r'[<>/\\":;?*|=]').hasMatch(name)) {
      return const CommandResult.failed(
        'Layer names cannot contain < > / \\ " : ; ? * | =',
      );
    }
    final clash = context.document.layers.keys.any(
      (existing) => existing.toLowerCase() == name.toLowerCase(),
    );
    if (clash) {
      return CommandResult.failed('Layer "$name" already exists.');
    }
    final lineWeightRaw = run.value<String>('lineWeight')?.trim();
    final lineWeight = lineWeightRaw == null || lineWeightRaw.isEmpty
        ? LineWeight.byDefault
        : LineWeight.tryParse(lineWeightRaw);
    if (lineWeight == null) {
      return CommandResult.failed('Unknown lineweight "$lineWeightRaw".');
    }
    final transparency = run.value<int>('transparency') ?? 0;
    if (transparency < 0 || transparency > 90) {
      return const CommandResult.failed(
        'Transparency must be between 0 and 90.',
      );
    }
    final frozen = run.value<bool>('frozen') ?? false;
    final makeCurrent = run.value<bool>('makeCurrent') ?? true;
    if (frozen && makeCurrent) {
      return const CommandResult.failed('A frozen layer cannot be current.');
    }
    final lineType = run.value<String>('lineType')?.trim() ?? '';
    if (lineType.isNotEmpty && !_lineTypeExists(context.document, lineType)) {
      return CommandResult.failed('Unknown linetype "$lineType".');
    }
    final layer = LayerDef(
      name: name,
      color: cadColorFromJson(run.value<String>('color') ?? '7'),
      lineType: lineType.isEmpty ? 'Continuous' : lineType,
      lineWeight: lineWeight,
      visible: run.value<bool>('visible') ?? true,
      frozen: frozen,
      locked: run.value<bool>('locked') ?? false,
      plottable: run.value<bool>('plottable') ?? true,
      transparency: transparency,
    );
    final committed = context.edit('New Layer', (transaction) {
      transaction.putLayer(layer);
      if (makeCurrent) transaction.setCurrentLayer(name);
    });
    if (committed == null) {
      return const CommandResult.failed('The layer was not created.');
    }
    context.ui.revealPanel('layers');
    return CommandResult(
      status: CommandStatus.ok,
      message: makeCurrent
          ? 'Layer "$name" created and made current.'
          : 'Layer "$name" created.',
      data: {'name': name},
      transaction: committed,
    );
  }

  static bool _lineTypeExists(CadDocument document, String name) {
    final needle = name.toLowerCase();
    if (document.lineTypes.keys.any((it) => it.toLowerCase() == needle)) {
      return true;
    }
    return LineTypeDef.builtins.any((it) => it.name.toLowerCase() == needle);
  }
}
