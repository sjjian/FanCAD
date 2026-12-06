import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command_base.dart';
import 'helpers.dart';

const _category = 'Modify';

class EditMoveCommand extends FanCadCommand {
  const EditMoveCommand();

  @override
  String get id => 'edit.move';
  @override
  String get title => 'Move';
  @override
  String get category => _category;
  @override
  List<String> get aliases => const ['m', 'move'];
  @override
  String? get icon => 'move';
  @override
  String get description => 'Moves the selected objects by a displacement.';
  @override
  List<CommandParam> get params => const [
    SelectionInputSpec(name: 'ids', description: 'Entities to operate on'),
    PointInputSpec(name: 'from', description: 'Base point'),
    PointInputSpec(name: 'to', description: 'Destination of the base point'),
  ];

  @override
  Future<CommandResult> run(CommandContext context) => editTransform(
    context,
    label: 'Move',
    copy: false,
    matrix: (from, to) => Mat3.translation(to.x - from.x, to.y - from.y),
  );
}
