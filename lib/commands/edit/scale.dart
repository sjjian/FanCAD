import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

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
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return const CommandResult.cancelled();
    final base = run.value<Vec2>('base')!;
    final factor = run.value<double>('factor')!;
    if (factor <= 0) {
      return const CommandResult.failed('The scale factor must be positive.');
    }
    return applyEditTransform(
      context,
      'Scale',
      ids,
      Mat3.scalingAbout(factor, factor, base),
      copy: false,
    );
  }
}
