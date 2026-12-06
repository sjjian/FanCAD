import 'package:fancad_command/fancad_command.dart';
import '../../services/clipboard.dart';

import '../command_base.dart';
import 'capture.dart';

const _category = 'Modify';

class CopyBaseCommand extends FanCadCommand implements CommandKeybindings {
  const CopyBaseCommand(this.store);

  final ClipboardStore store;

  @override
  String get id => 'edit.copyBase';
  @override
  String get title => 'Copy with Base Point';
  @override
  String get category => _category;
  @override
  List<String> get aliases => const ['copybase'];
  @override
  List<String> get keybindings => const ['ctrl+shift+c'];
  @override
  String get description =>
      'Copies the selected objects to the clipboard with a base point you '
      'pick, so PASTECLIP can land that point on the insertion.';
  @override
  List<CommandParam> get params => const [
    PointInputSpec(
      name: 'from',
      description: 'Base point stored on the clipboard',
    ),
    SelectionInputSpec(name: 'ids', description: 'Entities to operate on'),
  ];

  @override
  Future<CommandResult> run(CommandContext context) => captureClipboard(
    context,
    store,
    verb: 'COPYBASE',
    cut: false,
    askBase: true,
  );
}
