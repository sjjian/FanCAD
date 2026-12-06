import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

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
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final ids = [
      for (final entity in session.document.activeEntities)
        if (session.document.isSelectable(entity)) entity.id,
    ];
    session.selection.replace(ids);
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
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    session.selection.clear();
    return const CommandResult.ok();
  }
}
