import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../command.dart';
import '../command_base.dart';

const _select = 'Select';

const _allSpec = CommandSpec(
  id: 'select.all',
  title: 'Select All',
  category: _select,
  description: 'Selects every selectable object in the current space.',
  inputs: [],
);

const _noneSpec = CommandSpec(
  id: 'select.none',
  title: 'Deselect All',
  category: _select,
  description: 'Clears the selection.',
  inputs: [],
);

class SelectAllCommand extends Command implements CommandKeybindings {
  const SelectAllCommand();

  @override
  CommandSpec get spec => _allSpec;

  @override
  List<String> get keybindings => const ['ctrl+a'];

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final ids = [
      for (final entity in context.document.activeEntities)
        if (context.document.isSelectable(entity)) entity.id,
    ];
    context.selection.replace(ids);
    return CommandResult.ok(message: '${ids.length} object(s) selected.');
  }
}

class SelectNoneCommand extends Command implements CommandKeybindings {
  const SelectNoneCommand();

  @override
  CommandSpec get spec => _noneSpec;

  @override
  List<String> get keybindings => const ['ctrl+shift+a'];

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    context.selection.clear();
    return const CommandResult.ok();
  }
}
