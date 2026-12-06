import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _category = 'Output';

const _spec = CommandSpec(
  id: 'layout.list',
  title: 'List Layouts',
  category: _category,
  description: 'Lists model and paper-space layouts and their viewports.',
  inputs: [],
);

class LayoutListCommand extends Command {
  const LayoutListCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  CommandRisk get risk => CommandRisk.readOnly;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final layouts = [
      for (final layout in session.document.layouts)
        {
          'name': layout.name,
          'model': layout.isModelSpace,
          'paper': [layout.paperWidth, layout.paperHeight],
          'viewports': layout.viewports.length,
          'tabOrder': layout.tabOrder,
          'plotRotation': layout.plotRotation,
          'plotScale': layout.plotScale,
          'plotFit': layout.plotFit,
          'plotOffset': [layout.plotOffsetX, layout.plotOffsetY],
          'current': layout.name == session.document.activeLayoutName,
          if (layout.plotWindow case final box?)
            'plotWindow': [box.minX, box.minY, box.maxX, box.maxY],
        },
    ];
    return CommandResult.ok(
      message: '${layouts.length} layout(s).',
      data: {'layouts': layouts},
    );
  }
}
