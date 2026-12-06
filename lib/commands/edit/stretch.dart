import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import '../preview.dart';

import '../command.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.stretch',
  title: 'Stretch',
  category: _category,
  description:
      'Moves vertices inside a crossing window and leaves the rest '
      'anchored. Objects wholly captured by the window move as a body.',
  aliases: ['s', 'stretch'],
  inputs: [
    InputDecl(
      kind: InputKind.point,
      name: 'corner1',
      description: 'First corner of the stretch window',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'corner2',
      description: 'Opposite corner',
    ),
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      required: false,
      description: 'Objects to stretch; omitted uses whatever the window hits',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'from',
      description: 'Base point of the displacement',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'to',
      description: 'Second point of the displacement',
    ),
  ],
);

class EditStretchCommand extends Command {
  const EditStretchCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  String? get icon => 'stretch';

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final first = run.value<Vec2>('corner1')!;
    final second = run.value<Vec2>('corner2')!;
    final window = Bounds2.fromCorners(first, second);
    if (window.isEmpty || (window.width == 0 && window.height == 0)) {
      return const CommandResult.failed('The stretch window is empty.');
    }
    final ids =
        run.value<List<int>>('ids') ?? session.document.queryVisible(window);
    final from = run.value<Vec2>('from')!;
    final to = run.value<Vec2>('to')!;
    final delta = to - from;
    if (delta.lengthSquared < 1e-20) {
      return const CommandResult.cancelled('The displacement is zero.');
    }
    final committed = editCommand(session, run, 'Stretch', (transaction) {
      for (final id in ids) {
        final entity = session.document.entity(id);
        if (entity == null) continue;
        final stretched = EditOperations.stretch(entity, window, delta);
        if (stretched != null) transaction.modify(stretched);
      }
    });
    if (committed == null) {
      return const CommandResult.failed(
        'Nothing in the window had a vertex to stretch.',
      );
    }
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Stretched ${committed.change.modified.length} object(s).',
      data: {'ids': committed.change.modified},
      transaction: committed,
    );
  }

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) {
    if (current.name == 'corner2') {
      final first = partial.value<Vec2>('corner1');
      if (first == null) return null;
      return (cursor) => [OverlayRect(first, cursor, crossing: true)];
    }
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
