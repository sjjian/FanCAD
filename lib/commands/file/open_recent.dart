import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../command.dart';
import 'commands.dart';

const _category = 'File';

const _spec = CommandSpec(
  id: 'file.openRecent',
  title: 'Open Recent',
  category: _category,
  description: 'Reopens a recently used file.',
  inputs: [
    InputDecl(
      kind: InputKind.text,
      name: 'path',
      required: false,
      description: 'One of the recent paths',
    ),
  ],
);

class FileOpenRecentCommand extends Command {
  const FileOpenRecentCommand(this.files);

  final FileCommands files;

  @override
  CommandSpec get spec => _spec;

  @override
  bool get requiresDrawing => false;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final path = run.value<String>('path')?.trim() ?? '';
    if (path.isEmpty) {
      return const CommandResult.failed(
        'No recent file was chosen; there are no recent files.',
      );
    }
    final ok = await files.openFile(path);
    return ok
        ? CommandResult.ok(message: 'Opened $path')
        : CommandResult.failed('Could not open $path');
  }
}
