import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../command.dart';
import '../command_base.dart';
import 'commands.dart';

const _category = 'File';

const _spec = CommandSpec(
  id: 'file.close',
  title: 'Close Drawing',
  category: _category,
  description: 'Closes the drawing this command is targeting.',
  aliases: ['close'],
  inputs: [],
);

class FileCloseCommand extends Command implements CommandKeybindings {
  const FileCloseCommand(this.files);

  @override
  CommandSpec get spec => _spec;

  final FileCommands files;

  @override
  List<String> get keybindings => const ['ctrl+w'];

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    if (files.closeActive(context.session, force: false)) {
      return const CommandResult.ok();
    }
    // Unsaved work is the one case where a command refuses and hands the
    // decision back, rather than choosing on the user's behalf.
    final discard = await context.ui.requestApproval(
      'Unsaved changes',
      '"${context.drawing.drawingTitle(context.session)}" has unsaved changes.',
    );
    if (!discard) return const CommandResult.cancelled();
    files.closeActive(context.session, force: true);
    return const CommandResult.ok(message: 'Drawing closed.');
  }
}
