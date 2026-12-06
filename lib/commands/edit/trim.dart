import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import '../preview.dart';

const _category = 'Modify';

const _trimSpec = CommandSpec(
  id: 'edit.trim',
  title: 'Trim',
  category: _category,
  description:
      'Shortens a line, polyline or arc back to where it crosses the '
      'selected cutting edges. The part containing the pick point is '
      'removed. A closed polyline opens; a bulge is cut on the arc, not '
      'the chord.',
  aliases: ['tr', 'trim'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'edges',
      description: 'Cutting edges',
    ),
    InputDecl(
      kind: InputKind.entity,
      name: 'target',
      interactive: true,
      required: false,
      description: 'The line, polyline or arc to trim',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'pick',
      interactive: true,
      required: false,
      description: 'A point on the piece to remove',
    ),
  ],
);

const _extendSpec = CommandSpec(
  id: 'edit.extend',
  title: 'Extend',
  category: _category,
  description:
      'Lengthens a line, open polyline or arc until it meets the '
      'selected boundary edges. A bulge grows along its circle. The pick '
      'chooses which end moves.',
  aliases: ['ex', 'extend'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'edges',
      description: 'Boundary edges',
    ),
    InputDecl(
      kind: InputKind.entity,
      name: 'target',
      interactive: true,
      required: false,
      description: 'The line, polyline or arc to extend',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'pick',
      interactive: true,
      required: false,
      description: 'A point nearer the end to move',
    ),
  ],
);

class EditTrimCommand extends Command {
  const EditTrimCommand();

  @override
  CommandSpec get spec => _trimSpec;

  @override
  String? get icon => 'trim';

  @override
  Future<CommandResult> execute(DocumentSession session, CommandParams run) =>
      _trimOrExtend(run, session, extend: false);

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) => _trimOrExtendPreview(document, partial, current, extend: false);
}

class EditExtendCommand extends Command {
  const EditExtendCommand();

  @override
  CommandSpec get spec => _extendSpec;

  @override
  Future<CommandResult> execute(DocumentSession session, CommandParams run) =>
      _trimOrExtend(run, session, extend: true);

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) => _trimOrExtendPreview(document, partial, current, extend: true);
}

/// Ghosts the curve as it would look after the pick, using the same
/// [EditOperations] the command executes.
PreviewBuilder? _trimOrExtendPreview(
  CadDocument document,
  CommandParams partial,
  InputDecl current, {
  required bool extend,
}) {
  if (current.name != 'pick') return null;
  final targetId = partial.value<int>('target');
  if (targetId == null) return null;
  final target = document.entity(targetId);
  if (target is! Curve) return null;
  final edges = [
    for (final id in partial.value<List<int>>('edges') ?? const <int>[])
      ?document.entity(id),
  ];
  if (edges.isEmpty) return null;
  return (cursor) {
    final CadEntity? result;
    if (extend) {
      result = EditOperations.extend(target, edges, cursor);
    } else {
      final crossings = [
        for (final edge in edges)
          ...EditOperations.crossingsAlong(target, edge),
      ];
      result = EditOperations.trim(target, crossings, cursor);
    }
    return result == null ? const [] : previewOutline(document, result);
  };
}

Future<CommandResult> _trimOrExtend(
  CommandParams run,
  DocumentSession session, {
  required bool extend,
}) async {
  final verb = extend ? 'EXTEND' : 'TRIM';
  final edgeIds = run.value<List<int>>('edges') ?? const <int>[];
  if (edgeIds.isEmpty) return const CommandResult.cancelled();
  final edges = <CadEntity>[
    for (final id in edgeIds) ?session.document.entity(id),
  ];

  final suppliedTarget = run.value<int>('target');
  final targets = [?suppliedTarget];
  if (targets.isEmpty) return const CommandResult.cancelled();
  final suppliedPick = run.value<Vec2>('pick');

  var changed = 0;
  CommittedTransaction? last;
  for (final targetId in targets) {
    final target = session.document.entity(targetId);
    if (target is! LineEntity &&
        target is! PolylineEntity &&
        target is! ArcEntity &&
        target is! EllipseEntity &&
        target is! SplineEntity) {
      if (suppliedTarget != null) {
        return CommandResult.failed(
          '$verb supports lines, polylines, arcs, ellipses and splines.',
        );
      }
      continue;
    }
    final curve = target as Curve;
    if (extend && curve.isLoop) {
      if (suppliedTarget != null) {
        return const CommandResult.failed(
          'EXTEND cannot change a closed curve.',
        );
      }
      continue;
    }
    final CadEntity? result;
    if (extend) {
      result = EditOperations.extend(curve, edges, suppliedPick);
    } else {
      final crossings = <Vec2>[
        for (final edge in edges) ...EditOperations.crossingsAlong(curve, edge),
      ];
      // Without a pick point there is no way to know which side to discard,
      // so the middle of the object is the least surprising guess.
      result = EditOperations.trim(
        curve,
        crossings,
        suppliedPick ?? curve.along(0.5),
      );
    }
    if (result == null) {
      if (suppliedTarget != null) {
        return CommandResult.failed(
          '$verb found no usable intersection with the selected edges.',
        );
      }
      continue;
    }
    final modified = result;
    last = editCommand(session, run, extend ? 'Extend' : 'Trim', (transaction) {
      transaction.modify(modified);
    });
    if (last != null) changed++;
    session.selection.clear();
  }

  if (changed == 0) return const CommandResult.cancelled();
  return CommandResult(
    status: CommandStatus.ok,
    message: '$verb: $changed object(s) modified.',
    transaction: last,
  );
}
