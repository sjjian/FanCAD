import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../../services/clipboard.dart';
import '../command.dart';
import 'capture.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.pasteOrig',
  title: 'Paste to Original Coordinates',
  category: _category,
  description:
      'Pastes clipboard objects at the coordinates they had in the source '
      'drawing, without asking for an insertion point.',
  aliases: ['pasteorig'],
  inputs: [],
);

class PasteOrigCommand extends Command {
  const PasteOrigCommand(this.store);

  final ClipboardStore store;

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) =>
      pasteClipboard(context, store, asBlock: false, original: true);
}
