import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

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
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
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
      context,
      'Mirror',
      ids,
      Mat3.mirror(first, second - first),
      copy: run.value<bool>('keepOriginal') ?? true,
    );
  }
}
