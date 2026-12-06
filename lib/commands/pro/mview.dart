import 'dart:math' as math;

import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _category = 'Output';

const _spec = CommandSpec(
  id: 'layout.mview',
  title: 'Make Viewport',
  category: _category,
  description:
      'Cuts a window on the current paper layout that looks into model '
      'space. The model is framed in the rectangle unless a scale is '
      'supplied.',
  aliases: ['mview', 'mv'],
  inputs: [
    InputDecl(
      kind: InputKind.point,
      name: 'corner1',
      description: 'First corner on the sheet',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'corner2',
      description: 'Opposite corner on the sheet',
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'scale',
      required: false,
      description: 'Model units per paper unit. Omit to fit the model.',
    ),
  ],
);

class LayoutMviewCommand extends Command {
  const LayoutMviewCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final layout = context.document.activeLayout;
    if (layout.isModelSpace) {
      return const CommandResult.failed('MVIEW only works on a paper layout.');
    }

    final first = run.value<Vec2>('corner1')!;
    final second = run.value<Vec2>('corner2')!;
    final paper = Bounds2.fromCorners(first, second);
    if (paper.width <= 0 || paper.height <= 0) {
      return const CommandResult.failed('The viewport has no area.');
    }

    final model = context.document.boundsOf(
      context.document.modelSpaceBlockName,
    );
    final supplied = run.value<double>('scale');
    var scale = 1.0;
    if (supplied != null && supplied > 0) {
      scale = supplied;
    } else if (model.isNotEmpty) {
      final candidates = <double>[
        if (model.width > 0) paper.width / model.width,
        if (model.height > 0) paper.height / model.height,
      ];
      if (candidates.isNotEmpty) {
        scale = candidates.reduce(math.min);
      }
    }

    final viewport = PaperViewport(
      paperBounds: paper,
      modelCenter: model.isEmpty ? const Vec2.zero() : model.center,
      scale: scale,
      layer: context.document.currentLayer,
    );
    final committed = context.edit('MVIEW', (transaction) {
      transaction.putLayout(
        layout.copyWith(viewports: [...layout.viewports, viewport]),
      );
    });
    if (committed == null) {
      return const CommandResult.failed('The viewport was not created.');
    }
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Viewport added to ${layout.name}.',
      data: {
        'layout': layout.name,
        'viewports': context.document.activeLayout.viewports.length,
        'scale': scale,
      },
      transaction: committed,
    );
  }
}
