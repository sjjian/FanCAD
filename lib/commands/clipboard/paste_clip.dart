import 'package:fancad_command/fancad_command.dart';
import '../../services/clipboard.dart';

import '../command_base.dart';
import 'capture.dart';

const _category = 'Modify';

class PasteClipCommand extends FanCadCommand implements CommandKeybindings {
  const PasteClipCommand(this.store);

  final ClipboardStore store;

  @override
  String get id => 'edit.pasteClip';
  @override
  String get title => 'Paste';
  @override
  String get category => _category;
  @override
  List<String> get aliases => const ['pasteclip'];
  @override
  List<String> get keybindings => const ['ctrl+v'];
  @override
  String get description =>
      'Pastes clipboard objects at an insertion point. The stored base '
      'point lands on that click.';
  @override
  List<CommandParam> get params => const [
    PointInputSpec(
      name: 'to',
      description: 'Insertion point for the clipboard base',
    ),
  ];

  @override
  Future<CommandResult> run(CommandContext context) =>
      pasteClipboard(context, store, asBlock: false, original: false);
}

class PasteBlockCommand extends FanCadCommand implements CommandKeybindings {
  const PasteBlockCommand(this.store);

  final ClipboardStore store;

  @override
  String get id => 'edit.pasteBlock';
  @override
  String get title => 'Paste as Block';
  @override
  String get category => _category;
  @override
  List<String> get aliases => const ['pasteblock'];
  @override
  List<String> get keybindings => const ['ctrl+shift+v'];
  @override
  String get description =>
      'Pastes clipboard objects as one anonymous block reference. The '
      'stored base point lands on the insertion point you pick.';
  @override
  List<CommandParam> get params => const [
    PointInputSpec(
      name: 'to',
      description: 'Insertion point for the new block',
    ),
  ];

  @override
  Future<CommandResult> run(CommandContext context) =>
      pasteClipboard(context, store, asBlock: true, original: false);
}
