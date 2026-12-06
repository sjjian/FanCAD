import 'package:fancad_command/fancad_command.dart';

import '../command_base.dart';
import 'layer_helpers.dart';

const _layers = 'Layers';

class LayerIsolateCommand extends FanCadCommand {
  const LayerIsolateCommand();

  @override
  String get id => 'layer.isolate';
  @override
  String get title => 'Isolate Layer';
  @override
  String get category => _layers;
  @override
  List<String> get aliases => const ['layiso'];
  @override
  String get description => 'Turns off every layer except the named one.';
  @override
  List<CommandParam> get params => const [
    TextInputSpec(name: 'name', description: 'Layer name'),
  ];

  @override
  Future<CommandResult> run(CommandContext context) async {
    final name = await resolveLayerName(
      context,
      context.l10n.prompt_enter_layer_to_isolate,
    );
    if (context.document.layer(name) == null) {
      return CommandResult.failed('There is no layer named "$name".');
    }
    final committed = context.edit('Isolate Layer', (transaction) {
      for (final layer in context.document.layers.values) {
        transaction.putLayer(layer.copyWith(visible: layer.name == name));
      }
    });
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Isolated layer "$name".',
      transaction: committed,
    );
  }
}
