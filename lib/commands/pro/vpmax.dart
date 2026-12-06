import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../command.dart';
import 'viewport_helpers.dart';

const _category = 'Output';

const _spec = CommandSpec(
  id: 'layout.vpmax',
  title: 'Maximize Viewport',
  category: _category,
  description:
      'Opens model space framed to a paper viewport so the model can '
      'be edited through that window. VPMIN returns to the sheet.',
  aliases: ['vpmax'],
  inputs: [
    InputDecl(
      kind: InputKind.integer,
      name: 'index',
      description: 'Viewport index on the current layout, from 0',
      required: false,
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'point',
      description: 'A point on the viewport to maximize',
      required: false,
    ),
  ],
);

class LayoutVpmaxCommand extends Command {
  const LayoutVpmaxCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    if (context.drawing.maximizedLayout(context.session) != null &&
        context.document.activeLayout.isModelSpace) {
      return CommandResult.ok(
        message: 'Viewport is already maximized.',
        data: {
          'layout': context.drawing.maximizedLayout(context.session),
          'index': context.drawing.maximizedViewport(context.session),
        },
      );
    }
    final layout = context.document.activeLayout;
    if (layout.isModelSpace) {
      return const CommandResult.failed('VPMAX only works on a paper layout.');
    }
    if (layout.viewports.isEmpty) {
      return const CommandResult.failed('This layout has no viewports.');
    }
    final index = viewportIndexFrom(run, context, layout);
    if (index == null) {
      return const CommandResult.failed('No viewport was selected.');
    }
    final viewport = layout.viewports[index];
    if (!viewport.isOn) {
      return const CommandResult.failed(
        'Turn the viewport on before maximizing it.',
      );
    }
    final model = context.document.layouts.firstWhere(
      (item) => item.isModelSpace,
    );
    if (!context.document.setActiveLayout(model.name)) {
      return const CommandResult.failed('Model space is missing.');
    }
    context.drawing.setMaximizedViewport(
      context.session,
      layout: layout.name,
      index: index,
    );
    context.view.invalidate();
    context.view.zoomTo(viewport.modelWindow);
    return CommandResult.ok(
      message: 'Maximized viewport $index from ${layout.name}.',
      data: {
        'layout': layout.name,
        'index': index,
        'center': [viewport.modelCenter.x, viewport.modelCenter.y],
        'scale': viewport.scale,
      },
    );
  }
}
