import 'package:fancad_command/fancad_command.dart';

import '../command_base.dart';
import 'layer_helpers.dart';

const _layers = 'Layers';

class LayerSetCurrentCommand extends FanCadCommand {
  const LayerSetCurrentCommand();

  @override
  String get id => 'layer.setCurrent';
  @override
  String get title => 'Set Current Layer';
  @override
  String get category => _layers;
  @override
  List<String> get aliases => const ['clayer'];
  @override
  String get description => 'Chooses the layer new objects are created on.';
  @override
  List<CommandParam> get params => const [
    TextInputSpec(name: 'name', description: 'Layer name'),
  ];

  @override
  Future<CommandResult> run(CommandContext context) async {
    final name = await resolveLayerName(
      context,
      context.l10n.prompt_enter_layer_name,
    );
    if (context.document.layer(name) == null) {
      return CommandResult.failed('There is no layer named "$name".');
    }
    final committed = context.edit('Current Layer', (transaction) {
      transaction.setCurrentLayer(name);
    });
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Current layer is now "$name".',
      transaction: committed,
    );
  }
}
