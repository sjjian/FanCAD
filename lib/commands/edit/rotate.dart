import 'dart:math' as math;

import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import '../preview.dart';

import '../command.dart';
import 'helpers.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.rotate',
  title: 'Rotate',
  category: _category,
  description:
      'Rotates the selected objects about a base point. The angle is in '
      'degrees, counter-clockwise.',
  aliases: ['ro', 'rotate'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'base',
      description: 'Centre of rotation',
    ),
    InputDecl(
      kind: InputKind.angle,
      name: 'angle',
      description: 'Rotation in degrees, counter-clockwise',
    ),
  ],
);

class EditRotateCommand extends Command {
  const EditRotateCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  String? get icon => 'rotate';

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return const CommandResult.cancelled();
    final base = run.value<Vec2>('base')!;
    final angle = (run.value<double>('angle') ?? 0) * math.pi / 180;
    return applyEditTransform(
      session,
      run,
      'Rotate',
      ids,
      Mat3.rotationAbout(angle, base),
      copy: false,
    );
  }

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) {
    if (current.name != 'angle') return null;
    final base = partial.value<Vec2>('base');
    final ids = partial.value<List<int>>('ids') ?? const <int>[];
    if (base == null || ids.isEmpty) return null;
    final ghosts = previewOutlines(document, ids);
    if (ghosts.isEmpty) return null;
    return (cursor) {
      final delta = cursor - base;
      final angle = delta.length < 1e-12 ? 0.0 : delta.angle;
      final matrix = Mat3.rotationAbout(angle, base);
      return [
        for (final shape in ghosts) shape.transformed(matrix),
        OverlayLine(base, cursor),
      ];
    };
  }
}
