import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import '../preview.dart';
import 'helpers.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.align',
  title: 'Align',
  category: _category,
  description:
      'Moves the selection so a source point lands on a destination '
      'point. A second pair rotates to match the two directions; an '
      'optional scale matches the two lengths.',
  aliases: ['al', 'align'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'source1',
      description: 'First source point',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'dest1',
      description: 'First destination point',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'source2',
      required: false,
      description: 'Second source point',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'dest2',
      required: false,
      description: 'Second destination point',
    ),
    InputDecl(
      kind: InputKind.confirm,
      name: 'scale',
      required: false,
      defaultValue: false,
      description: 'Scale so the two segments end up the same length',
    ),
  ],
);

class EditAlignCommand extends Command {
  const EditAlignCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return const CommandResult.cancelled();
    final source1 = run.value<Vec2>('source1')!;
    final dest1 = run.value<Vec2>('dest1')!;
    final source2 = run.value<Vec2>('source2');
    final dest2 = run.value<Vec2>('dest2');
    return applyEditTransform(
      session,
      run,
      'Align',
      ids,
      Mat3.align(
        source1,
        dest1,
        source2: source2,
        dest2: dest2,
        scale: run.value<bool>('scale') ?? false,
      ),
      copy: false,
    );
  }

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) {
    if (current.name != 'dest1') return null;
    final source1 = partial.value<Vec2>('source1');
    final ids = partial.value<List<int>>('ids') ?? const <int>[];
    if (source1 == null || ids.isEmpty) return null;
    final ghosts = previewOutlines(document, ids);
    if (ghosts.isEmpty) return null;
    return (cursor) {
      final delta = cursor - source1;
      return [
        for (final shape in ghosts) shape.translated(delta),
        OverlayLine(source1, cursor),
      ];
    };
  }
}
