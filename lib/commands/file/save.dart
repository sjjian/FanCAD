import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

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
  const FileSaveCommand(this.files);

  final FileCommands files;

  @override
  CommandSpec get spec => _spec;

  @override
  String? get icon => 'save';

  @override
  List<String> get keybindings => const ['ctrl+s'];

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    var path = context.drawing.drawingPath(context.session);
    if (path == null || path.isEmpty) {
      late final String? chosen;
      try {
        chosen = await files.pickSavePath(
          context.drawing.drawingTitle(context.session),
        );
      } catch (error) {
        return CommandResult.failed('The file dialog failed: $error');
      }
      if (chosen == null) return const CommandResult.cancelled();
      path = chosen;
    }
    final written = await files.saveActive(context.session, path);
    return written == null
        ? const CommandResult.failed('The file was not written.')
        : CommandResult.ok(message: 'Saved to $written');
  }
}

class FileSaveAsCommand extends Command implements CommandKeybindings {
  const FileSaveAsCommand(this.files);

  final FileCommands files;

  @override
  CommandSpec get spec => _saveAsSpec;

  @override
  List<String> get keybindings => const ['ctrl+shift+s'];

  /// Writes any path it is given, including over another file.
  @override
  CommandRisk get risk => CommandRisk.destructive;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    var path = run.value<String>('path');
    if (path == null || path.isEmpty) {
      late final String? chosen;
      try {
        chosen = await files.pickSavePath(
          context.drawing.drawingTitle(context.session),
        );
      } catch (error) {
        return CommandResult.failed('The file dialog failed: $error');
      }
      if (chosen == null) return const CommandResult.cancelled();
      path = chosen;
    }
    final written = await files.saveActive(context.session, path);
    return written == null
        ? const CommandResult.failed('The file was not written.')
        : CommandResult.ok(message: 'Saved to $written');
  }
}
