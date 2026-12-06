import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../command.dart';
import '../command_base.dart';
import 'commands.dart';

const _category = 'File';

const _spec = CommandSpec(
  id: 'file.new',
  title: 'New Drawing',
  category: _category,
  description: 'Creates an empty drawing in a new tab.',
  aliases: ['new'],
  inputs: [],
);

class FileNewCommand extends Command implements CommandKeybindings {
  const FileNewCommand(this.files);

  @override
  CommandSpec get spec => _spec;

  final FileCommands files;

  @override
  bool get requiresDrawing => false;
  @override
  String? get icon => 'file-new';
  @override
  List<String> get keybindings => const ['ctrl+n'];

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    files.newDocument();
    return const CommandResult.ok(message: 'New drawing created.');
  }
}
