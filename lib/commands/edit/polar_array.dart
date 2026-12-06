import 'dart:math' as math;

import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import '../preview.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.polarArray',
  title: 'Polar Array',
  category: _category,
  description:
      'Creates copies of the selected objects rotated about a centre. A fill '
      'of 360° spaces items around the full circle; a smaller fill spaces '
      'them from the original through that angle, inclusive.',
  aliases: ['arraypolar', 'polararray'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
    InputDecl(
      kind: InputKind.integer,
      name: 'count',
      description: 'Number of items, including the original',
    ),
    InputDecl(
      kind: InputKind.angle,
      name: 'fillAngle',
      required: false,
      defaultValue: 360.0,
      description: 'Angle to fill, in degrees, default 360',
    ),
    InputDecl(
      kind: InputKind.confirm,
      name: 'rotateItems',
      required: false,
      defaultValue: true,
      description: 'Rotate each copy as it is placed',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'center',
      description: 'Centre of the array',
    ),
  ],
);

class EditPolarArrayCommand extends Command {
  const EditPolarArrayCommand(CommandHost host) : super(host: host);

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return const CommandResult.cancelled();
    final count = run.value<int>('count') ?? 6;
    if (count < 2) {
      return const CommandResult.failed(
        'A polar array needs at least two items.',
      );
    }
    final fillDegrees = run.value<double>('fillAngle') ?? 360;
    if (fillDegrees.abs() < 1e-9) {
      return const CommandResult.failed('The fill angle cannot be zero.');
    }
    final rotateItems = run.value<bool>('rotateItems') ?? true;

    // A full circle uses count equal intervals so the last copy does not
    // land on the original; a partial fill includes both ends, so one
    // fewer interval.
    final fullCircle = (fillDegrees.abs() - 360).abs() < 1e-6;
    final step =
        (fillDegrees * math.pi / 180) / (fullCircle ? count : count - 1);

    var box = const Bounds2.empty();
    for (final id in ids) {
      final entity = session.document.entity(id);
      if (entity != null) {
        box = box.union(session.document.boundsOfEntity(entity));
      }
    }
    final centroid = box.isEmpty ? const Vec2.zero() : box.center;
    final center = run.value<Vec2>('center')!;

    Mat3 matrixFor(double angle) {
      if (rotateItems) return Mat3.rotationAbout(angle, center);
      final moved = centroid.rotated(angle, center);
      return Mat3.translation(moved.x - centroid.x, moved.y - centroid.y);
    }

    final copies = count - 1;
    if (copies * ids.length > 5000) {
      final proceed = await shell.requestApproval(
        'Create a large array?',
        'This would add ${copies * ids.length} objects to the drawing.',
      );
      if (!proceed) return const CommandResult.cancelled();
    }

    final committed = editCommand(session, run, 'Polar Array', (transaction) {
      for (var i = 1; i < count; i++) {
        transaction.duplicate(ids, matrixFor(step * i));
      }
    });
    if (committed == null) {
      return const CommandResult.failed('Nothing was arrayed.');
    }
    session.selection.replace(committed.change.added);
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Polar array: ${committed.change.added.length} copies created.',
      data: {'ids': committed.change.added},
      transaction: committed,
    );
  }

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) {
    if (current.name != 'center') return null;
    final ids = partial.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return null;
    final count = partial.value<int>('count') ?? 6;
    if (count < 2) return null;
    final fillDegrees = partial.value<double>('fillAngle') ?? 360;
    if (fillDegrees.abs() < 1e-9) return null;
    final rotateItems = partial.value<bool>('rotateItems') ?? true;
    final ghosts = previewOutlines(document, ids);
    if (ghosts.isEmpty) return null;

    final fullCircle = (fillDegrees.abs() - 360).abs() < 1e-6;
    final step =
        (fillDegrees * math.pi / 180) / (fullCircle ? count : count - 1);

    var box = const Bounds2.empty();
    for (final id in ids) {
      if (document.entity(id) case final entity?) {
        box = box.union(document.boundsOfEntity(entity));
      }
    }
    final centroid = box.isEmpty ? const Vec2.zero() : box.center;

    return (cursor) {
      final shapes = <OverlayShape>[];
      for (var i = 1; i < count; i++) {
        final angle = step * i;
        final matrix = rotateItems
            ? Mat3.rotationAbout(angle, cursor)
            : Mat3.translation(
                centroid.rotated(angle, cursor).x - centroid.x,
                centroid.rotated(angle, cursor).y - centroid.y,
              );
        for (final shape in ghosts) {
          shapes.add(shape.transformed(matrix));
        }
      }
      return shapes;
    };
  }
}
