import 'package:fancad_command/fancad_command.dart';

import '../command_base.dart';
import 'layer_helpers.dart';

const _layers = 'Layers';

class LayerDeleteCommand extends FanCadCommand {
  const LayerDeleteCommand();

  @override
  String get id => 'layer.delete';
  @override
  String get title => 'Delete Layer';
  @override
  String get category => _layers;
  @override
  CommandRisk get risk => CommandRisk.destructive;
  @override
  AiExposure get aiExposure => AiExposure.approvalRequired;
  @override
  String get description =>
      'Deletes a layer and everything on it. The layer named 0 cannot be '
      'deleted.';
  @override
  List<CommandParam> get params => const [
    TextInputSpec(name: 'name', type: ParamType.layer),
  ];

  @override
  Future<CommandResult> run(CommandContext context) async {
    final name = await resolveLayerName(
      context,
      context.l10n.prompt_enter_layer_to_delete,
    );
    if (name == '0' || name.toLowerCase() == 'defpoints') {
      return const CommandResult.failed('This layer cannot be deleted.');
    }
    if (context.document.layer(name) == null) {
      return CommandResult.failed('There is no layer named "$name".');
    }
    final victims = [
      for (final entity in context.document.entities)
        if (entity.props.layer == name) entity.id,
    ];
    if (victims.isNotEmpty) {
      final proceed = await context.services.requestApproval(
        'Delete layer "$name"?',
        'This also deletes ${victims.length} object(s) on that layer.',
      );
      if (!proceed) return const CommandResult.cancelled();
    }
    final committed = context.edit('Delete Layer', (transaction) {
      if (context.document.currentLayer == name) {
        transaction.setCurrentLayer('0');
      }
      transaction
        ..eraseAll(victims)
        ..removeLayer(name);
    });
    if (committed == null) {
      return const CommandResult.failed('The layer was not deleted.');
    }
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Deleted layer "$name" and ${victims.length} object(s).',
      transaction: committed,
    );
  }
}
