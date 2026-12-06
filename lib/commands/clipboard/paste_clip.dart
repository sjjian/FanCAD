import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../services/clipboard.dart';
import '../command.dart';
import '../command_base.dart';
import 'capture.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.pasteClip',
  title: 'Paste',
  category: _category,
  description:
      'Pastes clipboard objects at an insertion point. The stored base '
      'point lands on that click.',
  aliases: ['pasteclip'],
  inputs: [
    InputDecl(
      kind: InputKind.point,
      name: 'to',
      description: 'Insertion point for the clipboard base',
    ),
  ],
);

const _blockSpec = CommandSpec(
  id: 'edit.pasteBlock',
  title: 'Paste as Block',
  category: _category,
  description:
      'Pastes clipboard objects as one anonymous block reference. The '
      'stored base point lands on the insertion point you pick.',
  aliases: ['pasteblock'],
  inputs: [
    InputDecl(
      kind: InputKind.point,
      name: 'to',
      description: 'Insertion point for the new block',
    ),
  ],
);

class PasteClipCommand extends Command implements CommandKeybindings {
  const PasteClipCommand(this.store);

  final ClipboardStore store;

  @override
  CommandSpec get spec => _spec;

  @override
  List<String> get keybindings => const ['ctrl+v'];

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) =>
      pasteClipboard(
        context,
        store,
        asBlock: false,
        original: false,
        to: run.value<Vec2>('to'),
      );
}

class PasteBlockCommand extends Command implements CommandKeybindings {
  const PasteBlockCommand(this.store);

  final ClipboardStore store;

  @override
  CommandSpec get spec => _blockSpec;

  @override
  List<String> get keybindings => const ['ctrl+shift+v'];

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) =>
      pasteClipboard(
        context,
        store,
        asBlock: true,
        original: false,
        to: run.value<Vec2>('to'),
      );
}
