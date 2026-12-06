import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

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
  const LayoutVpmaxCommand(CommandHost host) : super(host: host);

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(DocumentSession session, CommandParams run) async {
    if (shell.maximizedLayout(session) != null &&
        session.document.activeLayout.isModelSpace) {
      return CommandResult.ok(
        message: 'Viewport is already maximized.',
        data: {
          'layout': shell.maximizedLayout(session),
          'index': shell.maximizedViewport(session),
        },
      );
    }
    final layout = session.document.activeLayout;
    if (layout.isModelSpace) {
      return const CommandResult.failed('VPMAX only works on a paper layout.');
    }
    if (layout.viewports.isEmpty) {
      return const CommandResult.failed('This layout has no viewports.');
    }
    final index = viewportIndexFrom(run, session, layout);
    if (index == null) {
      return const CommandResult.failed('No viewport was selected.');
    }
    final viewport = layout.viewports[index];
    if (!viewport.isOn) {
      return const CommandResult.failed(
        'Turn the viewport on before maximizing it.',
      );
    }
    final model = session.document.layouts.firstWhere(
      (item) => item.isModelSpace,
    );
    if (!session.document.setActiveLayout(model.name)) {
      return const CommandResult.failed('Model space is missing.');
    }
    shell.setMaximizedViewport(
      session,
      layout: layout.name,
      index: index,
    );
    shell.invalidate();
    shell.zoomTo(viewport.modelWindow);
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
