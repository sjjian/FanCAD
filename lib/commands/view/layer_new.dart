import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command_base.dart';

const _layers = 'Layers';

class LayerNewCommand extends FanCadCommand {
  const LayerNewCommand();

  @override
  String get id => 'layer.new';
  @override
  String get title => 'New Layer';
  @override
  String get category => _layers;
  @override
  String get description =>
      'Creates a layer with the given properties and, by default, makes it '
      'current.';
  @override
  List<ParamSpec> get params => const [
    ParamSpec(name: 'name', type: ParamType.text),
    ParamSpec(
      name: 'color',
      type: ParamType.text,
      description: 'ACI index or #rrggbb',
      required: false,
      defaultValue: '7',
    ),
    ParamSpec(name: 'lineType', type: ParamType.text, required: false),
    ParamSpec(name: 'lineWeight', type: ParamType.text, required: false),
    ParamSpec(name: 'plottable', type: ParamType.boolean, required: false),
    ParamSpec(name: 'transparency', type: ParamType.integer, required: false),
    ParamSpec(name: 'visible', type: ParamType.boolean, required: false),
    ParamSpec(name: 'frozen', type: ParamType.boolean, required: false),
    ParamSpec(name: 'locked', type: ParamType.boolean, required: false),
    ParamSpec(name: 'makeCurrent', type: ParamType.boolean, required: false),
  ];

  @override
  Future<CommandResult> run(CommandContext context) async {
    final name = context.args.text('name')?.trim() ?? '';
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
    final lineWeightRaw = context.args.text('lineWeight')?.trim();
    final lineWeight = lineWeightRaw == null || lineWeightRaw.isEmpty
        ? LineWeight.byDefault
        : LineWeight.tryParse(lineWeightRaw);
    if (lineWeight == null) {
      return CommandResult.failed('Unknown lineweight "$lineWeightRaw".');
    }
    final transparency = context.args.integer('transparency') ?? 0;
    if (transparency < 0 || transparency > 90) {
      return const CommandResult.failed(
        'Transparency must be between 0 and 90.',
      );
    }
    final frozen = context.args.boolean('frozen') ?? false;
    final makeCurrent = context.args.boolean('makeCurrent') ?? true;
    if (frozen && makeCurrent) {
      return const CommandResult.failed('A frozen layer cannot be current.');
    }
    final lineType = context.args.text('lineType')?.trim() ?? '';
    if (lineType.isNotEmpty && !_lineTypeExists(context.document, lineType)) {
      return CommandResult.failed('Unknown linetype "$lineType".');
    }
    final layer = LayerDef(
      name: name,
      color: cadColorFromJson(context.args.text('color') ?? '7'),
      lineType: lineType.isEmpty ? 'Continuous' : lineType,
      lineWeight: lineWeight,
      visible: context.args.boolean('visible') ?? true,
      frozen: frozen,
      locked: context.args.boolean('locked') ?? false,
      plottable: context.args.boolean('plottable') ?? true,
      transparency: transparency,
    );
    final committed = context.edit('New Layer', (transaction) {
      transaction.putLayer(layer);
      if (makeCurrent) transaction.setCurrentLayer(name);
    });
    if (committed == null) {
      return const CommandResult.failed('The layer was not created.');
    }
    context.services.revealPanel('layers');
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
