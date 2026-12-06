import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import '../command_base.dart';

const _select = 'Select';

const _isolateSpec = CommandSpec(
  id: 'view.isolateObjects',
  title: 'Isolate Objects',
  category: _select,
  description:
      'Hides every object in the current space except the selection, so the '
      'rest of the drawing is out of the way without being deleted.',
  aliases: ['isolate', 'isolateobjects'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
  ],
);

const _hideSpec = CommandSpec(
  id: 'view.hideObjects',
  title: 'Hide Objects',
  category: _select,
  description: 'Hides the selected objects without deleting them.',
  aliases: ['hide', 'hideobjects'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
  ],
);

class ViewIsolateObjectsCommand extends Command implements CommandKeybindings {
  const ViewIsolateObjectsCommand();

  @override
  CommandSpec get spec => _isolateSpec;

  @override
  List<String> get keybindings => const ['ctrl+shift+i'];

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return const CommandResult.cancelled();
    final keep = ids.toSet();
    final hidden = [
      for (final entity in session.document.activeEntities)
        if (!keep.contains(entity.id) && entity.props.visible) entity.id,
    ];
    if (hidden.isEmpty) {
      return const CommandResult.ok(
        message: 'The rest of the drawing is already hidden.',
      );
    }
    final committed = editCommand(session, run, 'Isolate Objects', (
      transaction,
    ) {
      transaction.setVisibleOf(hidden, false);
    });
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Isolated ${keep.length} object(s); hid ${hidden.length}.',
      transaction: committed,
    );
  }
}

class ViewHideObjectsCommand extends Command implements CommandKeybindings {
  const ViewHideObjectsCommand();

  @override
  CommandSpec get spec => _hideSpec;

  @override
  List<String> get keybindings => const ['ctrl+shift+h'];

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return const CommandResult.cancelled();
    final committed = editCommand(session, run, 'Hide Objects', (transaction) {
      transaction.setVisibleOf(ids, false);
    });
    session.selection.clear();
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Hid ${ids.length} object(s).',
      transaction: committed,
    );
  }
}
