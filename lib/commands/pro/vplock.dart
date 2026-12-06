import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../command.dart';
import 'viewport_helpers.dart';

const _category = 'Output';

const _spec = CommandSpec(
  id: 'layout.vplock',
  title: 'Viewport Lock',
  category: _category,
  description:
      'Locks or unlocks a paper viewport so VPSCALE cannot change the '
      'view. Omit locked to toggle. The window frame can still move.',
  aliases: ['vplock', 'mviewlock'],
  inputs: [
    InputDecl(
      kind: InputKind.confirm,
      name: 'locked',
      description: 'Omit to toggle',
      required: false,
    ),
    InputDecl(
      kind: InputKind.integer,
      name: 'index',
      description: 'Viewport index on the current layout, from 0',
      required: false,
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'point',
      description: 'A point on the viewport to lock',
      required: false,
    ),
  ],
);

class LayoutVplockCommand extends Command {
  const LayoutVplockCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final layout = context.document.activeLayout;
    if (layout.isModelSpace) {
      return const CommandResult.failed('VPLOCK only works on a paper layout.');
    }
    if (layout.viewports.isEmpty) {
      return const CommandResult.failed('This layout has no viewports.');
    }

    final index = viewportIndexFrom(run, context, layout);
    if (index == null) {
      return const CommandResult.failed('No viewport was selected.');
    }
    final viewport = layout.viewports[index];
    final locked = run.value<bool>('locked') ?? !viewport.locked;
    if (locked == viewport.locked) {
      return CommandResult.ok(
        message: 'Viewport is already ${locked ? 'locked' : 'unlocked'}.',
        data: {'index': index, 'locked': locked},
      );
    }

    final committed = context.edit('Viewport lock', (transaction) {
      final next = [...layout.viewports];
      next[index] = viewport.copyWith(locked: locked);
      transaction.putLayout(layout.copyWith(viewports: next));
    });
    if (committed == null) {
      return const CommandResult.failed('The lock was not changed.');
    }
    context.view.invalidate();
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Viewport is now ${locked ? 'locked' : 'unlocked'}.',
      data: {'index': index, 'locked': locked},
      transaction: committed,
    );
  }
}
