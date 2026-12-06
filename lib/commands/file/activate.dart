import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../command.dart';
import 'commands.dart';

const _category = 'File';

const _spec = CommandSpec(
  id: 'file.activate',
  title: 'Activate Drawing',
  category: _category,
  description:
      'Brings an open drawing to the front. Pass id from file.list, or a '
      'unique path or title.',
  inputs: [
    InputDecl(
      kind: InputKind.text,
      name: 'id',
      required: false,
      description: 'Session id from file.list',
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'path',
      required: false,
      description: 'File path of an open drawing',
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'title',
      required: false,
      description: 'Tab title; must be unique',
    ),
  ],
);

class FileActivateCommand extends Command {
  const FileActivateCommand(this.files);

  @override
  CommandSpec get spec => _spec;

  final FileCommands files;

  @override
  bool get requiresDrawing => false;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final selector = _activateSelector(run);
    if (selector.isEmpty) {
      return const CommandResult.failed(
        'file.activate needs id, path, or title. Call file.list first.',
      );
    }
    final activate = files.activateDrawing;
    if (activate == null) {
      return const CommandResult.failed('file.activate is not available.');
    }
    final error = activate(selector);
    if (error != null) return CommandResult.failed(error);
    return CommandResult.ok(message: 'Activated $selector.');
  }
}

String _activateSelector(CommandRun run) {
  for (final name in const ['id', 'path', 'title']) {
    final value = run.value<String>(name)?.trim();
    if (value != null && value.isNotEmpty) return value;
  }
  return '';
}
