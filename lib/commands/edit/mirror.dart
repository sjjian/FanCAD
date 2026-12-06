import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import '../preview.dart';

import '../command.dart';
import 'helpers.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.mirror',
  title: 'Mirror',
  category: _category,
  description: 'Mirrors the selected objects across a line.',
  aliases: ['mi', 'mirror'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'first',
      description: 'First point of the mirror line',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'second',
      description: 'Second point of the mirror line',
    ),
    InputDecl(
      kind: InputKind.confirm,
      name: 'keepOriginal',
      required: false,
      defaultValue: true,
      description: 'Keep the source objects as well as the mirrored copies',
    ),
  ],
);

class EditMirrorCommand extends Command {
  const EditMirrorCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return const CommandResult.cancelled();
    final first = run.value<Vec2>('first')!;
    final second = run.value<Vec2>('second')!;
    if (first.distanceTo(second) < 1e-12) {
      return const CommandResult.failed(
        'The two points of the mirror line coincide.',
      );
    }
    return applyEditTransform(
      session,
      run,
      'Mirror',
      ids,
      Mat3.mirror(first, second - first),
      copy: run.value<bool>('keepOriginal') ?? true,
    );
  }

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) {
    final first = partial.value<Vec2>('first');
    final ids = partial.value<List<int>>('ids') ?? const <int>[];
    if (first == null || ids.isEmpty) return null;
    final ghosts = previewOutlines(document, ids);
    if (ghosts.isEmpty) return null;
    if (current.name == 'second') {
      return (cursor) {
        final delta = cursor - first;
        if (delta.length < 1e-12) return [OverlayLine(first, cursor)];
        final matrix = Mat3.mirror(first, delta);
        return [
          for (final shape in ghosts) shape.transformed(matrix),
          OverlayLine(first, cursor),
        ];
      };
    }
    if (current.name != 'keepOriginal') return null;
    final second = partial.value<Vec2>('second');
    if (second == null) return null;
    final delta = second - first;
    if (delta.length < 1e-12) return null;
    final matrix = Mat3.mirror(first, delta);
    return (_) => [for (final shape in ghosts) shape.transformed(matrix)];
  }
}
