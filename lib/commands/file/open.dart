import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../command.dart';
import '../command_base.dart';
import 'commands.dart';
import 'dialog.dart';

const _category = 'File';

const _spec = CommandSpec(
  id: 'file.open',
  title: 'Open...',
  category: _category,
  description: 'Opens a DWG or DXF file.',
  aliases: ['open'],
  inputs: [
    InputDecl(
      kind: InputKind.text,
      name: 'path',
      required: false,
      description: 'Absolute path to the file',
    ),
  ],
);

class FileOpenCommand extends Command implements CommandKeybindings {
  const FileOpenCommand(this.files);

  final FileCommands files;

  @override
  CommandSpec get spec => _spec;

  @override
  bool get requiresDrawing => false;

  @override
  String? get icon => 'file-open';

  @override
  List<String> get keybindings => const ['ctrl+o'];

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    var path = run.value<String>('path');
    if (path == null || path.isEmpty) {
      late final String? file;
      try {
        file = await openFileDialog();
      } catch (error) {
        return CommandResult.failed('The file dialog failed: $error');
      }
      if (file == null) return const CommandResult.cancelled();
      path = file;
    }
    context.write('Opening $path …');
    final ok = await files.openFile(path);
    return ok
        ? CommandResult.ok(message: 'Opened $path')
        : CommandResult.failed('Could not open $path');
  }
}
