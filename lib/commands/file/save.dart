import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import '../command_base.dart';
import 'commands.dart';

const _category = 'File';

const _spec = CommandSpec(
  id: 'file.save',
  title: 'Save',
  category: _category,
  description:
      'Saves the drawing this command is targeting, asking for a path when it '
      'has never been saved.',
  aliases: ['save', 'qsave'],
  inputs: [],
);

const _saveAsSpec = CommandSpec(
  id: 'file.saveAs',
  title: 'Save As...',
  category: _category,
  description: 'Saves the drawing this command is targeting to a new file.',
  aliases: ['saveas'],
  inputs: [
    InputDecl(
      kind: InputKind.text,
      name: 'path',
      required: false,
      description: 'Destination path',
    ),
  ],
);

class FileSaveCommand extends Command implements CommandKeybindings {
  const FileSaveCommand(this.files, CommandHost host) : super(host: host);

  final FileCommands files;

  @override
  CommandSpec get spec => _spec;

  @override
  String? get icon => 'save';

  @override
  List<String> get keybindings => const ['ctrl+s'];

  @override
  Future<CommandResult> execute(DocumentSession session, CommandParams run) async {
    var path = shell.drawingPath(session);
    if (path == null || path.isEmpty) {
      late final String? chosen;
      try {
        chosen = await files.pickSavePath(
          shell.drawingTitle(session),
        );
      } catch (error) {
        return CommandResult.failed('The file dialog failed: $error');
      }
      if (chosen == null) return const CommandResult.cancelled();
      path = chosen;
    }
    final written = await files.saveActive(session, path);
    return written == null
        ? const CommandResult.failed('The file was not written.')
        : CommandResult.ok(message: 'Saved to $written');
  }
}

class FileSaveAsCommand extends Command implements CommandKeybindings {
  const FileSaveAsCommand(this.files, CommandHost host) : super(host: host);

  final FileCommands files;

  @override
  CommandSpec get spec => _saveAsSpec;

  @override
  List<String> get keybindings => const ['ctrl+shift+s'];

  /// Writes any path it is given, including over another file.
  @override
  CommandRisk get risk => CommandRisk.destructive;

  @override
  Future<CommandResult> execute(DocumentSession session, CommandParams run) async {
    var path = run.value<String>('path');
    if (path == null || path.isEmpty) {
      late final String? chosen;
      try {
        chosen = await files.pickSavePath(
          shell.drawingTitle(session),
        );
      } catch (error) {
        return CommandResult.failed('The file dialog failed: $error');
      }
      if (chosen == null) return const CommandResult.cancelled();
      path = chosen;
    }
    final written = await files.saveActive(session, path);
    return written == null
        ? const CommandResult.failed('The file was not written.')
        : CommandResult.ok(message: 'Saved to $written');
  }
}
