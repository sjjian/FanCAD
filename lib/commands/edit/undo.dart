import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../command.dart';
import '../command_base.dart';

const _category = 'Modify';

const _undoSpec = CommandSpec(
  id: 'edit.undo',
  title: 'Undo',
  category: _category,
  description: 'Reverses the most recent change.',
  aliases: ['u', 'undo'],
  inputs: [],
);

const _redoSpec = CommandSpec(
  id: 'edit.redo',
  title: 'Redo',
  category: _category,
  description: 'Re-applies the most recently undone change.',
  aliases: ['redo'],
  inputs: [],
);

class EditUndoCommand extends Command implements CommandKeybindings {
  const EditUndoCommand();

  @override
  CommandSpec get spec => _undoSpec;

  @override
  String? get icon => 'undo';

  @override
  List<String> get keybindings => const ['ctrl+z'];

  @override
  bool get repeatable => false;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final label = context.session.history.nextUndoLabel;
    if (!context.session.undo()) {
      return const CommandResult.failed('There is nothing to undo.');
    }
    return CommandResult.ok(message: 'Undo: ${label ?? 'change reversed'}');
  }
}

class EditRedoCommand extends Command implements CommandKeybindings {
  const EditRedoCommand();

  @override
  CommandSpec get spec => _redoSpec;

  @override
  String? get icon => 'redo';

  @override
  List<String> get keybindings => const ['ctrl+shift+z'];

  @override
  bool get repeatable => false;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final label = context.session.history.nextRedoLabel;
    if (!context.session.redo()) {
      return const CommandResult.failed('There is nothing to redo.');
    }
    return CommandResult.ok(message: 'Redo: ${label ?? 'change re-applied'}');
  }
}
