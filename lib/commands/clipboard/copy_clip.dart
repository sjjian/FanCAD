import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../../services/clipboard.dart';
import '../command.dart';
import '../command_base.dart';
import 'capture.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.copyClip',
  title: 'Copy to Clipboard',
  category: _category,
  description:
      'Copies the selected objects to the clipboard. The lower-left of '
      'the selection is the paste base. Paste in this drawing or another '
      'tab with PASTECLIP.',
  aliases: ['copyclip'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
  ],
);

const _cutSpec = CommandSpec(
  id: 'edit.cutClip',
  title: 'Cut',
  category: _category,
  description:
      'Copies the selected objects to the clipboard and deletes them from '
      'the drawing. Objects on a locked layer stay; the clipboard still '
      'holds a copy.',
  aliases: ['cutclip'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
  ],
);

class CopyClipCommand extends Command {
  const CopyClipCommand(this.store);

  final ClipboardStore store;

  @override
  CommandSpec get spec => _spec;

  @override
  String? get icon => 'copy';

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) =>
      captureClipboard(
        context,
        store,
        ids: run.value<List<int>>('ids') ?? const <int>[],
        verb: 'COPYCLIP',
        cut: false,
      );
}

class CutClipCommand extends Command implements CommandKeybindings {
  const CutClipCommand(this.store);

  final ClipboardStore store;

  @override
  CommandSpec get spec => _cutSpec;

  @override
  List<String> get keybindings => const ['ctrl+x'];

  @override
  CommandRisk get risk => CommandRisk.destructive;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) =>
      captureClipboard(
        context,
        store,
        ids: run.value<List<int>>('ids') ?? const <int>[],
        verb: 'CUTCLIP',
        cut: true,
      );
}
