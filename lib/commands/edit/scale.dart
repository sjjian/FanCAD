import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import '../preview.dart';

import '../command.dart';
import 'helpers.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.scale',
  title: 'Scale',
  category: _category,
  description: 'Scales the selected objects uniformly about a base point.',
  aliases: ['sc', 'scale'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'base',
      description: 'Fixed point of the scaling',
    ),
    InputDecl(
      kind: InputKind.number,
      name: 'factor',
      description: 'Scale factor; 2 doubles the size, 0.5 halves it',
    ),
  ],
);

class EditScaleCommand extends Command {
  const EditScaleCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  String? get icon => 'scale';

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return const CommandResult.cancelled();
    final base = run.value<Vec2>('base')!;
    final factor = run.value<double>('factor')!;
    if (factor <= 0) {
      return const CommandResult.failed('The scale factor must be positive.');
    }
    return applyEditTransform(
      session,
      run,
      'Scale',
      ids,
      Mat3.scalingAbout(factor, factor, base),
      copy: false,
    );
  }

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) {
    if (current.name != 'factor') return null;
    final base = partial.value<Vec2>('base');
    final ids = partial.value<List<int>>('ids') ?? const <int>[];
    if (base == null || ids.isEmpty) return null;
    final ghosts = previewOutlines(document, ids);
    if (ghosts.isEmpty) return null;
    var reference = 0.0;
    for (final entity in previewEntities(document, ids)) {
      final bounds = document.boundsOfEntity(entity);
      if (bounds.isEmpty) continue;
      for (final corner in [
        Vec2(bounds.minX, bounds.minY),
        Vec2(bounds.maxX, bounds.minY),
        Vec2(bounds.maxX, bounds.maxY),
        Vec2(bounds.minX, bounds.maxY),
      ]) {
        final distance = base.distanceTo(corner);
        if (distance > reference) reference = distance;
      }
    }
    if (reference < 1e-9) return null;
    return (cursor) {
      final factor = base.distanceTo(cursor) / reference;
      if (factor <= 0) return [OverlayLine(base, cursor)];
      final matrix = Mat3.scalingAbout(factor, factor, base);
      return [
        for (final shape in ghosts) shape.transformed(matrix),
        OverlayLine(base, cursor),
      ];
    };
  }
}
