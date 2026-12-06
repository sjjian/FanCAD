import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'layout_helpers.dart';

const _category = 'Output';

const _spec = CommandSpec(
  id: 'layout.new',
  title: 'New Layout',
  category: _category,
  description:
      'Adds a paper-space layout tab and opens it. The sheet defaults '
      'to A4 landscape; pass width and height in millimetres to override, or '
      'makeActive=false to keep the current layout open.',
  aliases: ['layout', 'layoutnew'],
  inputs: [
    InputDecl(
      kind: InputKind.text,
      name: 'name',
      description: 'Tab name. Omit to use Layout1, Layout2, …',
      required: false,
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'width',
      description: 'Sheet width in millimetres',
      required: false,
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'height',
      description: 'Sheet height in millimetres',
      required: false,
    ),
    InputDecl(
      kind: InputKind.confirm,
      name: 'makeActive',
      description: 'Open the new layout. Defaults to true.',
      required: false,
    ),
  ],
);

class LayoutNewCommand extends Command {
  const LayoutNewCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final requested = run.value<String>('name')?.trim() ?? '';
    final name = requested.isEmpty
        ? nextLayoutName(context.document)
        : requested;
    if (name.toLowerCase() == 'model') {
      return const CommandResult.failed('Model is reserved.');
    }
    final clash = context.document.layouts.any(
      (layout) => layout.name.toLowerCase() == name.toLowerCase(),
    );
    if (clash) {
      return CommandResult.failed('Layout "$name" already exists.');
    }
    final width = run.value<double>('width') ?? 297;
    final height = run.value<double>('height') ?? 210;
    if (width <= 0 || height <= 0) {
      return const CommandResult.failed('The sheet needs a positive size.');
    }
    final makeActive = run.value<bool>('makeActive') ?? true;
    var tabOrder = 0;
    for (final layout in context.document.layouts) {
      if (layout.tabOrder > tabOrder) tabOrder = layout.tabOrder;
    }
    final layout = Layout(
      name: name,
      blockName: nextPaperBlock(context.document),
      tabOrder: tabOrder + 1,
      paperWidth: width,
      paperHeight: height,
    );
    final committed = context.edit('New Layout', (transaction) {
      transaction.putLayout(layout);
      if (makeActive) transaction.setActiveLayout(name);
    });
    if (committed == null) {
      return const CommandResult.failed('The layout was not created.');
    }
    context.view.invalidate();
    if (makeActive) context.view.zoomTo(null);
    return CommandResult(
      status: CommandStatus.ok,
      message: makeActive
          ? 'Layout "$name" created and opened.'
          : 'Layout "$name" created.',
      data: {
        'name': name,
        'block': layout.blockName,
        'paper': [width, height],
        'active': makeActive,
      },
      transaction: committed,
    );
  }
}
