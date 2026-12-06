import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import '../preview.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.break',
  title: 'Break',
  category: _category,
  description:
      'Splits a line, polyline or arc at a point, or removes the portion '
      'between two points. A bulge is split into two smaller arcs. A circle '
      'needs two points and keeps the counter-clockwise remnant from the '
      'second pick back to the first. Omit the second point to only split '
      '(arcs and open chains).',
  aliases: ['br', 'break'],
  inputs: [
    InputDecl(
      kind: InputKind.entity,
      name: 'target',
      interactive: true,
      required: false,
      description: 'The line, polyline, arc or circle to break',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'first',
      description: 'First break point',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'second',
      interactive: true,
      required: false,
      description: 'Second break point; omit to split at the first',
    ),
  ],
);

class EditBreakCommand extends Command {
  const EditBreakCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final targetId = run.value<int>('target');
    if (targetId == null) return const CommandResult.cancelled();
    final target = session.document.entity(targetId);
    if (target is! LineEntity &&
        target is! PolylineEntity &&
        target is! ArcEntity &&
        target is! CircleEntity) {
      return const CommandResult.failed(
        'Break supports lines, polylines, arcs and circles.',
      );
    }
    final first = run.value<Vec2>('first')!;
    final second = run.value<Vec2>('second');
    if (target is CircleEntity && second == null) {
      return const CommandResult.failed('A circle needs two break points.');
    }

    final pieces = EditOperations.breakCurve(target as Curve, first, second);
    if (pieces == null) {
      return const CommandResult.failed(
        'The break point is at an end of the object, so nothing changed.',
      );
    }

    final committed = editCommand(session, run, 'Break', (transaction) {
      if (pieces.isEmpty) {
        transaction.erase(targetId);
        return;
      }
      transaction.modify(pieces.first);
      for (var i = 1; i < pieces.length; i++) {
        transaction.add(pieces[i]);
      }
    });
    if (committed == null) {
      return const CommandResult.failed(
        'Nothing was broken; the object may be on a locked layer.',
      );
    }
    session.selection.replace([
      if (pieces.isNotEmpty) pieces.first.id,
      ...committed.change.added,
    ]);
    return CommandResult(
      status: CommandStatus.ok,
      message: pieces.isEmpty
          ? 'Break: the object was removed.'
          : pieces.length == 1
          ? 'Break: one remnant remains.'
          : 'Break: the object was split.',
      data: {
        'ids': [
          if (pieces.isNotEmpty) pieces.first.id,
          ...committed.change.added,
        ],
      },
      transaction: committed,
    );
  }

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) {
    if (current.name != 'second') return null;
    final targetId = partial.value<int>('target');
    final first = partial.value<Vec2>('first');
    if (targetId == null || first == null) return null;
    final target = document.entity(targetId);
    if (target is! LineEntity &&
        target is! PolylineEntity &&
        target is! ArcEntity &&
        target is! CircleEntity) {
      return null;
    }
    final curve = target as Curve;
    return (cursor) {
      final pieces = EditOperations.breakCurve(curve, first, cursor);
      if (pieces == null) return const [];
      return [for (final piece in pieces) ...previewOutline(document, piece)];
    };
  }
}
