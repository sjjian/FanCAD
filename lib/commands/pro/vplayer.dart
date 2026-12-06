import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'viewport_helpers.dart';

const _category = 'Output';

const _spec = CommandSpec(
  id: 'layout.vplayer',
  title: 'Viewport Layer Freeze',
  category: _category,
  description:
      'Freezes or thaws layers in one paper viewport. Other windows and '
      'model space keep their own visibility. Omit freeze to freeze.',
  aliases: ['vplayer', 'vpfreeze', 'vpthaw'],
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
      description: 'A point on the viewport to edit',
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'layers',
      description: 'Layer name, or a comma-separated list',
    ),
    InputDecl(
      kind: InputKind.confirm,
      name: 'freeze',
      required: false,
      description: 'true freezes, false thaws. Defaults to freeze',
    ),
  ],
);

class LayoutVplayerCommand extends Command {
  const LayoutVplayerCommand(CommandHost host) : super(host: host);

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
        'VPLAYER only works on a paper layout.',
      );
    }
    if (layout.viewports.isEmpty) {
      return const CommandResult.failed('This layout has no viewports.');
    }

    final index = _viewportIndex(run, session, layout);
    if (index == null) {
      return const CommandResult.failed('No viewport was selected.');
    }

    final raw = run.value<String>('layers') ?? '';
    final requested = [
      for (final part in raw.split(RegExp(r'[,;]')))
        if (part.trim().isNotEmpty) part.trim(),
    ];
    if (requested.isEmpty) {
      return const CommandResult.failed('Supply at least one layer name.');
    }

    final resolved = <String>[];
    for (final name in requested) {
      final layer = layerNamed(session.document, name);
      if (layer == null) {
        return CommandResult.failed('There is no layer named "$name".');
      }
      resolved.add(layer.name);
    }

    final viewport = layout.viewports[index];
    final freeze = run.value<bool>('freeze') ?? true;
    final nextFrozen = <String>[
      for (final name in viewport.frozenLayers)
        if (freeze ||
            !resolved.any((item) => item.toLowerCase() == name.toLowerCase()))
          name,
    ];
    if (freeze) {
      for (final name in resolved) {
        if (!nextFrozen.any(
          (item) => item.toLowerCase() == name.toLowerCase(),
        )) {
          nextFrozen.add(name);
        }
      }
    }
    if (sameLayerNames(nextFrozen, viewport.frozenLayers)) {
      return CommandResult.ok(
        message: freeze
            ? 'Those layers are already frozen in the viewport.'
            : 'Those layers are already thawed in the viewport.',
        data: {'index': index, 'frozen': viewport.frozenLayers},
      );
    }

    final committed = editCommand(session, run, 'Viewport layer', (
      transaction,
    ) {
      final next = [...layout.viewports];
      next[index] = viewport.copyWith(frozenLayers: nextFrozen);
      transaction.putLayout(layout.copyWith(viewports: next));
    });
    if (committed == null) {
      return const CommandResult.failed(
        'The viewport layers were not changed.',
      );
    }
    shell.invalidate();
    return CommandResult(
      status: CommandStatus.ok,
      message: freeze
          ? 'Froze ${resolved.length} layer(s) in viewport $index.'
          : 'Thawed ${resolved.length} layer(s) in viewport $index.',
      data: {'index': index, 'frozen': nextFrozen, 'changed': resolved},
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
