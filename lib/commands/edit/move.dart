import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import '../preview.dart';

import '../command.dart';
import 'helpers.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.move',
  title: 'Move',
  category: _category,
  description: 'Moves the selected objects by a displacement.',
  aliases: ['m', 'move'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
    InputDecl(kind: InputKind.point, name: 'from', description: 'Base point'),
    InputDecl(
      kind: InputKind.point,
      name: 'to',
      description: 'Destination of the base point',
    ),
  ],
);

class EditMoveCommand extends Command {
  const EditMoveCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  String? get icon => 'move';

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return const CommandResult.cancelled();
    final from = run.value<Vec2>('from')!;
    final to = run.value<Vec2>('to')!;
    return applyEditTransform(
      session,
      run,
      'Move',
      ids,
      Mat3.translation(to.x - from.x, to.y - from.y),
      copy: false,
    );
  }

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) {
    if (current.name != 'to') return null;
    final from = partial.value<Vec2>('from');
    final ids = partial.value<List<int>>('ids') ?? const <int>[];
    if (from == null || ids.isEmpty) return null;
    final ghosts = previewOutlines(document, ids);
    if (ghosts.isEmpty) return null;
    return (cursor) {
      final delta = cursor - from;
      return [
        for (final shape in ghosts) shape.translated(delta),
        OverlayLine(from, cursor),
      ];
    };
  }
}
