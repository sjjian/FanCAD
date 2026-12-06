import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.matchProp',
  title: 'Match Properties',
  category: _category,
  description:
      'Copies layer, colour, linetype, lineweight and the other display '
      'properties from a source object onto the destination objects. '
      'Visibility is left alone so isolate and hide stay intact.',
  aliases: ['ma', 'matchprop'],
  inputs: [
    InputDecl(
      kind: InputKind.entity,
      name: 'source',
      description: 'Object whose properties are copied',
    ),
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Objects that receive the properties',
    ),
  ],
);

class EditMatchPropCommand extends Command {
  const EditMatchPropCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final sourceId = run.value<int>('source');
    if (sourceId == null) return const CommandResult.cancelled();
    final source = session.document.entity(sourceId);
    if (source == null) {
      return const CommandResult.failed('The source object no longer exists.');
    }

    final destinations = (run.value<List<int>>('ids') ?? const <int>[])
        .where((id) => id != sourceId)
        .toList();
    if (destinations.isEmpty) return const CommandResult.cancelled();

    final committed = editCommand(session, run, 'Match Properties', (
      transaction,
    ) {
      for (final id in destinations) {
        final target = session.document.entity(id);
        if (target == null) continue;
        transaction.setProps(
          id,
          source.props.copyWith(visible: target.props.visible),
        );
      }
    });
    if (committed == null) {
      return const CommandResult.failed(
        'Nothing changed; the destinations already match or are locked.',
      );
    }
    return CommandResult(
      status: CommandStatus.ok,
      message:
          'Matched properties onto ${committed.change.modified.length} '
          'object(s).',
      data: {'ids': committed.change.modified},
      transaction: committed,
    );
  }
}
