import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'layout_helpers.dart';

const _category = 'Output';

const _spec = CommandSpec(
  id: 'layout.copy',
  title: 'Copy Layout',
  category: _category,
  description:
      'Duplicates a paper layout: sheet size, viewports, and the '
      'entities on that sheet. Model cannot be copied.',
  aliases: ['layoutcopy', 'copylayout'],
  inputs: [
    InputDecl(
      kind: InputKind.text,
      name: 'name',
      required: false,
      description: 'Tab to copy. Defaults to the current paper layout.',
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'to',
      required: false,
      description: 'Name of the new tab. Defaults to the next LayoutN.',
    ),
  ],
);

class LayoutCopyCommand extends Command {
  const LayoutCopyCommand(CommandHost host) : super(host: host);

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    var requested = run.value<String>('name')?.trim() ?? '';
    if (requested.isEmpty) {
      if (!session.document.activeLayout.isModelSpace) {
        requested = session.document.activeLayoutName;
      } else {
        return const CommandResult.failed('No layout was chosen.');
      }
    }
    final source = layoutNamed(session.document, requested);
    if (source == null) {
      return CommandResult.failed('No layout named $requested');
    }
    if (source.isModelSpace) {
      return const CommandResult.failed('Model cannot be copied.');
    }

    var destName = run.value<String>('to')?.trim() ?? '';
    if (destName.isEmpty) destName = nextLayoutName(session.document);
    if (destName.toLowerCase() == 'model') {
      return const CommandResult.failed('Model is reserved.');
    }
    final clash = session.document.layouts.any(
      (layout) => layout.name.toLowerCase() == destName.toLowerCase(),
    );
    if (clash) {
      return CommandResult.failed('Layout "$destName" already exists.');
    }

    var tabOrder = 0;
    for (final layout in session.document.layouts) {
      if (layout.tabOrder > tabOrder) tabOrder = layout.tabOrder;
    }
    final dest = Layout(
      name: destName,
      blockName: nextPaperBlock(session.document),
      tabOrder: tabOrder + 1,
      paperWidth: source.paperWidth,
      paperHeight: source.paperHeight,
      plotRotation: source.plotRotation,
      plotWindow: source.plotWindow,
      plotScale: source.plotScale,
      plotFit: source.plotFit,
      plotOffsetX: source.plotOffsetX,
      plotOffsetY: source.plotOffsetY,
      viewports: [...source.viewports],
    );
    final paper = session.document.entitiesOf(source.blockName).toList();
    final committed = editCommand(session, run, 'Copy Layout', (transaction) {
      transaction
        ..putLayout(dest)
        ..setActiveLayout(destName);
      for (final entity in paper) {
        transaction.add(entity.withId(0), blockName: dest.blockName);
      }
    });
    if (committed == null) {
      return const CommandResult.failed('The layout was not copied.');
    }
    shell.invalidate();
    shell.zoomTo(null);
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Layout "$destName" copied from "${source.name}".',
      data: {
        'name': destName,
        'from': source.name,
        'block': dest.blockName,
        'entities': paper.length,
        'viewports': dest.viewports.length,
      },
      transaction: committed,
    );
  }
}
