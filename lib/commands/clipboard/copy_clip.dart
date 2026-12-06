import 'package:fancad_command/fancad_command.dart';
import '../../services/clipboard.dart';

import '../command_base.dart';
import 'capture.dart';

const _category = 'Modify';

class CopyClipCommand extends FanCadCommand {
  const CopyClipCommand(this.store);

  final ClipboardStore store;

  @override
  String get id => 'edit.copyClip';
  @override
  String get title => 'Copy to Clipboard';
  @override
  String get category => _category;
  @override
  List<String> get aliases => const ['copyclip'];
  @override
  String? get icon => 'copy';
  @override
  String get description =>
      'Copies the selected objects to the clipboard. The lower-left of '
      'the selection is the paste base. Paste in this drawing or another '
      'tab with PASTECLIP.';
  @override
  List<CommandParam> get params => const [
    SelectionInputSpec(name: 'ids', description: 'Entities to operate on'),
  ];

  @override
  Future<CommandResult> run(CommandContext context) =>
      captureClipboard(context, store, verb: 'COPYCLIP', cut: false);
}

class CutClipCommand extends FanCadCommand implements CommandKeybindings {
  const CutClipCommand(this.store);

  final ClipboardStore store;

  @override
  String get id => 'edit.cutClip';
  @override
  String get title => 'Cut';
  @override
  String get category => _category;
  @override
  List<String> get aliases => const ['cutclip'];
  @override
  List<String> get keybindings => const ['ctrl+x'];
  @override
  CommandRisk get risk => CommandRisk.destructive;
  @override
  AiExposure get aiExposure => AiExposure.approvalRequired;
  @override
  String get description =>
      'Copies the selected objects to the clipboard and deletes them from '
      'the drawing. Objects on a locked layer stay; the clipboard still '
      'holds a copy.';
  @override
  List<CommandParam> get params => const [
    SelectionInputSpec(name: 'ids', description: 'Entities to operate on'),
  ];

  @override
  Future<CommandResult> run(CommandContext context) =>
      captureClipboard(context, store, verb: 'CUTCLIP', cut: true);
}
