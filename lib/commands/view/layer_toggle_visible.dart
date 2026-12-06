import 'package:fancad_command/fancad_command.dart';

import '../command_base.dart';
import 'layer_helpers.dart';

const _layers = 'Layers';

class LayerToggleVisibleCommand extends FanCadCommand {
  const LayerToggleVisibleCommand();

  @override
  String get id => 'layer.toggleVisible';
  @override
  String get title => 'Toggle Layer Visibility';
  @override
  String get category => _layers;
  @override
  String get description => 'Turns a layer on or off.';
  @override
  List<ParamSpec> get params => const [
    ParamSpec(name: 'name', type: ParamType.layer),
    ParamSpec(
      name: 'visible',
      type: ParamType.boolean,
      description: 'Omit to toggle',
      required: false,
    ),
  ];

  @override
  Future<CommandResult> run(CommandContext context) async {
    final name = await resolveLayerName(
      context,
      context.l10n.prompt_enter_layer_name,
    );
    final layer = context.document.layer(name);
    if (layer == null) {
      return CommandResult.failed('There is no layer named "$name".');
    }
    final visible = context.args.boolean('visible') ?? !layer.visible;
    final committed = context.edit('Layer Visibility', (transaction) {
      transaction.putLayer(layer.copyWith(visible: visible));
    });
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Layer "$name" is now ${visible ? 'on' : 'off'}.',
      transaction: committed,
    );
  }
}
