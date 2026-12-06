import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../command.dart';
import 'viewport_helpers.dart';

const _category = 'Output';

const _spec = CommandSpec(
  id: 'layout.vpon',
  title: 'Viewport On',
  category: _category,
  description:
      'Turns a paper viewport on or off. An off window keeps its frame '
      'but hides the model and is skipped when plotting. Omit on to toggle.',
  aliases: ['vpon', 'vpoff', 'mviewon', 'mviewoff'],
  inputs: [
    InputDecl(
      kind: InputKind.confirm,
      name: 'on',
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
      description: 'A point on the viewport to switch',
      required: false,
    ),
  ],
);

class LayoutVponCommand extends Command {
  const LayoutVponCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final layout = context.document.activeLayout;
    if (layout.isModelSpace) {
      return const CommandResult.failed('VPON only works on a paper layout.');
    }
    if (layout.viewports.isEmpty) {
      return const CommandResult.failed('This layout has no viewports.');
    }

    final index = viewportIndexFrom(run, context, layout);
    if (index == null) {
      return const CommandResult.failed('No viewport was selected.');
    }
    final viewport = layout.viewports[index];
    final on = run.value<bool>('on') ?? !viewport.isOn;
    if (on == viewport.isOn) {
      return CommandResult.ok(
        message: 'Viewport is already ${on ? 'on' : 'off'}.',
        data: {'index': index, 'on': on},
      );
    }

    final committed = context.edit('Viewport on', (transaction) {
      final next = [...layout.viewports];
      next[index] = viewport.copyWith(isOn: on);
      transaction.putLayout(layout.copyWith(viewports: next));
    });
    if (committed == null) {
      return const CommandResult.failed('The viewport was not changed.');
    }
    context.view.invalidate();
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Viewport is now ${on ? 'on' : 'off'}.',
      data: {'index': index, 'on': on},
      transaction: committed,
    );
  }
}
