import 'dart:math' as math;

import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _category = 'Output';

const _spec = CommandSpec(
  id: 'layout.vpscale',
  title: 'Viewport Scale',
  category: _category,
  description:
      'Sets the scale of a paper viewport (model units per paper unit). '
      'Pass fit=true to frame the model again. A locked viewport is refused.',
  aliases: ['vpscale', 'zoomvp'],
  inputs: [
    InputDecl(
      kind: InputKind.integer,
      name: 'index',
      required: false,
      description: 'Viewport index on the current layout, from 0',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'point',
      required: false,
      description: 'A point on the viewport to scale',
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'scale',
      required: false,
      description: 'Model units per paper unit',
    ),
    InputDecl(
      kind: InputKind.confirm,
      name: 'fit',
      required: false,
      description: 'Frame the model in the window',
    ),
  ],
);

class LayoutVpscaleCommand extends Command {
  const LayoutVpscaleCommand(CommandHost host) : super(host: host);

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final layout = session.document.activeLayout;
    if (layout.isModelSpace) {
      return const CommandResult.failed(
        'VPSCALE only works on a paper layout.',
      );
    }
    if (layout.viewports.isEmpty) {
      return const CommandResult.failed('This layout has no viewports.');
    }

    final index = _viewportIndex(run, session, layout);
    if (index == null) {
      return const CommandResult.failed('No viewport was selected.');
    }
    final viewport = layout.viewports[index];
    if (viewport.locked) {
      return const CommandResult.failed('The viewport is locked.');
    }

    final fit = run.value<bool>('fit') ?? false;
    late final double scale;
    var center = viewport.modelCenter;
    if (fit) {
      final model = session.document.boundsOf(
        session.document.modelSpaceBlockName,
      );
      final paper = viewport.paperBounds;
      var next = 1.0;
      if (model.isNotEmpty) {
        final candidates = <double>[
          if (model.width > 0) paper.width / model.width,
          if (model.height > 0) paper.height / model.height,
        ];
        if (candidates.isNotEmpty) next = candidates.reduce(math.min);
        center = model.center;
      }
      scale = next;
    } else {
      scale = run.value<double>('scale') ?? viewport.scale;
    }
    if (scale <= 0) {
      return const CommandResult.failed('Scale must be positive.');
    }
    if (scale == viewport.scale && center == viewport.modelCenter) {
      return CommandResult.ok(
        message: 'Viewport scale is already $scale.',
        data: {'index': index, 'scale': scale},
      );
    }

    final committed = editCommand(session, run, 'Viewport scale', (
      transaction,
    ) {
      final next = [...layout.viewports];
      next[index] = viewport.copyWith(scale: scale, modelCenter: center);
      transaction.putLayout(layout.copyWith(viewports: next));
    });
    if (committed == null) {
      return const CommandResult.failed('The scale was not changed.');
    }
    shell.invalidate();
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Viewport scale is $scale.',
      data: {'index': index, 'scale': scale},
      transaction: committed,
    );
  }
}

/// The caller's index, the live selection, or the only viewport on the sheet.
int? _viewportIndex(CommandParams run, DocumentSession session, Layout layout) {
  final requested = run.value<int>('index');
  if (requested != null) {
    return requested >= 0 && requested < layout.viewports.length
        ? requested
        : null;
  }
  final selected = session.selection.viewportIndices;
  if (selected.length == 1 &&
      selected.single >= 0 &&
      selected.single < layout.viewports.length) {
    return selected.single;
  }
  if (layout.viewports.length == 1) return 0;
  return null;
}
