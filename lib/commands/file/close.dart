import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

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
  const FileCloseCommand(this.files, CommandHost host) : super(host: host);

  @override
  CommandSpec get spec => _spec;

  final FileCommands files;

  @override
  List<String> get keybindings => const ['ctrl+w'];

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    if (files.closeActive(session, force: false)) {
      return const CommandResult.ok();
    }
    // Unsaved work is the one case where a command refuses and hands the
    // decision back, rather than choosing on the user's behalf.
    final discard = await shell.requestApproval(
      'Unsaved changes',
      '"${shell.drawingTitle(session)}" has unsaved changes.',
    );
    if (!discard) return const CommandResult.cancelled();
    files.closeActive(session, force: true);
    return const CommandResult.ok(message: 'Drawing closed.');
  }
}
