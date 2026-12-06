import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'layout_helpers.dart';

const _category = 'Output';

/// Edits one layout: name, sheet size, plot placement and active state.
///
/// This replaces `layout.rename`, `layout.set` and `layout.pagesetup`. Only
/// [makeActive] switches without a transaction; every property change is one
/// undo step.
const _spec = CommandSpec(
  id: 'layout.update',
  title: 'Edit Layout',
  category: _category,
  description:
      'Renames a paper layout, changes its sheet size or plot placement, or '
      'switches the active layout. Model can be activated but not resized.',
  inputs: [
    InputDecl(
      kind: InputKind.text,
      name: 'name',
      description: 'Layout to edit. Defaults to the current paper tab.',
      required: false,
    ),
    InputDecl(kind: InputKind.text, name: 'newName', required: false),
    InputDecl(kind: InputKind.distance, name: 'width', required: false),
    InputDecl(kind: InputKind.distance, name: 'height', required: false),
    InputDecl(kind: InputKind.angle, name: 'rotation', required: false),
    InputDecl(kind: InputKind.point, name: 'corner1', required: false),
    InputDecl(kind: InputKind.point, name: 'corner2', required: false),
    InputDecl(kind: InputKind.confirm, name: 'window', required: false),
    InputDecl(kind: InputKind.distance, name: 'scale', required: false),
    InputDecl(kind: InputKind.confirm, name: 'fit', required: false),
    InputDecl(kind: InputKind.point, name: 'offset', required: false),
    InputDecl(kind: InputKind.confirm, name: 'makeActive', required: false),
  ],
);

class LayoutUpdateCommand extends Command {
  const LayoutUpdateCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    var requested = run.value<String>('name')?.trim() ?? '';
    if (requested.isEmpty) requested = context.document.activeLayoutName;
    final source = layoutNamed(context.document, requested);
    if (source == null) {
      return CommandResult.failed('No layout named $requested');
    }

    final makeActive = run.value<bool>('makeActive') ?? false;
    if (source.isModelSpace &&
        const [
          'width',
          'height',
          'rotation',
          'fit',
          'scale',
          'offset',
          'corner1',
          'corner2',
          'window',
        ].any(run.has)) {
      return const CommandResult.failed('Model has no paper size.');
    }
    final requestedName = run.value<String>('newName')?.trim() ?? '';
    final newName = requestedName.isEmpty ? source.name : requestedName;
    final rename = newName != source.name;
    if (rename && source.isModelSpace) {
      return const CommandResult.failed('Model cannot be renamed.');
    }
    if (rename && newName.toLowerCase() == 'model') {
      return const CommandResult.failed('Model is reserved.');
    }
    if (rename) {
      final clash = context.document.layouts.any(
        (layout) =>
            layout.name.toLowerCase() == newName.toLowerCase() &&
            layout.name.toLowerCase() != source.name.toLowerCase(),
      );
      if (clash) {
        return CommandResult.failed('Layout "$newName" already exists.');
      }
    }

    final changed = _changedLayout(run, context, source);
    if (changed.error != null) return CommandResult.failed(changed.error!);
    final updated = changed.layout;

    if (!changed.didChange && !rename && !makeActive) {
      return CommandResult.ok(
        message: 'Layout "${source.name}" is unchanged.',
        data: {'name': source.name},
      );
    }
    if (!changed.didChange && !rename) {
      _activate(context, newName);
      return CommandResult.ok(
        message: 'Active layout is $newName',
        data: {'name': newName, 'active': true},
      );
    }

    final wasActive = context.document.activeLayoutName == source.name;
    final switchAfterCommit = makeActive && !wasActive;
    final committed = context.edit('Edit Layout', (transaction) {
      if (rename) {
        transaction.putLayout(updated.copyWith(name: newName));
        if (wasActive) transaction.setActiveLayout(newName);
        transaction.removeLayout(source.name);
      } else {
        transaction.putLayout(updated);
      }
    });
    if (committed == null) {
      return const CommandResult.failed('The layout was not changed.');
    }

    final maximized = context.drawing.maximizedLayout(context.session);
    if (rename && maximized == source.name) {
      context.drawing.setMaximizedViewport(
        context.session,
        layout: newName,
        index: context.drawing.maximizedViewport(context.session),
      );
    }
    if (switchAfterCommit) {
      _activate(context, newName);
    } else {
      context.view.invalidate();
      if (wasActive && changed.paperChanged) context.view.zoomTo(null);
    }
    return CommandResult(
      status: CommandStatus.ok,
      message: rename
          ? 'Layout "${source.name}" is now "$newName".'
          : 'Layout "$newName" updated.',
      data: {
        'name': newName,
        'from': source.name,
        'paper': [updated.paperWidth, updated.paperHeight],
        'rotation': updated.plotRotation,
        if (makeActive) 'active': true,
      },
      transaction: committed,
    );
  }

  void _activate(CommandContext context, String name) {
    if (context.document.activeLayoutName == name) return;
    context.document.setActiveLayout(name);
    context.drawing.setMaximizedViewport(context.session);
    context.view.invalidate();
    context.view.zoomTo(null);
  }

  _LayoutChange _changedLayout(
    CommandRun run,
    CommandContext context,
    Layout layout,
  ) {
    if (layout.isModelSpace) return _LayoutChange(layout: layout);
    final width = run.value<double>('width') ?? layout.paperWidth;
    final height = run.value<double>('height') ?? layout.paperHeight;
    if (width <= 0 || height <= 0) {
      return _LayoutChange(
        layout: layout,
        error: 'The sheet needs a positive size.',
      );
    }
    final rotationArg =
        run.value<double>('rotation') ?? run.value<int>('rotation');
    final rotation = rotationArg == null
        ? layout.plotRotation
        : Layout.normalizePlotRotation(rotationArg);
    final window = _plotWindow(run, context, layout);
    if (window.error != null) {
      return _LayoutChange(layout: layout, error: window.error);
    }
    final clearWindow = run.value<bool>('window') == false;
    final fit = run.value<bool>('fit') ?? layout.plotFit;
    final scale = run.value<double>('scale') ?? layout.plotScale;
    if (!fit && scale <= 0) {
      return _LayoutChange(
        layout: layout,
        error: 'Plot scale must be positive.',
      );
    }
    final offset = run.value<Vec2>('offset');
    final offsetX = offset?.x ?? layout.plotOffsetX;
    final offsetY = offset?.y ?? layout.plotOffsetY;

    var updated = layout.copyWith(
      paperWidth: width,
      paperHeight: height,
      plotRotation: rotation,
      plotScale: scale,
      plotFit: fit,
      plotOffsetX: offsetX,
      plotOffsetY: offsetY,
    );
    if (clearWindow) {
      updated = updated.copyWith(plotWindow: null);
    } else if (window.bounds != null) {
      updated = updated.copyWith(plotWindow: window.bounds);
    }
    final paperChanged =
        width != layout.paperWidth ||
        height != layout.paperHeight ||
        rotation != layout.plotRotation;
    final didChange =
        paperChanged ||
        !_sameBox(updated.plotWindow, layout.plotWindow) ||
        fit != layout.plotFit ||
        (updated.plotScale - layout.plotScale).abs() > 1e-12 ||
        (updated.plotOffsetX - layout.plotOffsetX).abs() > 1e-12 ||
        (updated.plotOffsetY - layout.plotOffsetY).abs() > 1e-12;
    return _LayoutChange(
      layout: updated,
      didChange: didChange,
      paperChanged: paperChanged,
    );
  }

  static _WindowChange _plotWindow(
    CommandRun run,
    CommandContext context,
    Layout layout,
  ) {
    if (run.value<bool>('window') == false) {
      return const _WindowChange();
    }
    final first = run.value<Vec2>('corner1');
    final second = run.value<Vec2>('corner2');
    if (first == null && second == null) return const _WindowChange();
    if (first == null || second == null) {
      return const _WindowChange(error: 'Plot window needs both corners.');
    }
    final box = Bounds2.fromCorners(first, second);
    if (box.width <= 1e-9 || box.height <= 1e-9) {
      return const _WindowChange(
        error: 'Plot window must have a positive size.',
      );
    }
    return _WindowChange(bounds: box);
  }

  static bool _sameBox(Bounds2? a, Bounds2? b) {
    if (a == null && b == null) return true;
    if (a == null || b == null) return false;
    return (a.minX - b.minX).abs() <= 1e-9 &&
        (a.minY - b.minY).abs() <= 1e-9 &&
        (a.maxX - b.maxX).abs() <= 1e-9 &&
        (a.maxY - b.maxY).abs() <= 1e-9;
  }
}

class _LayoutChange {
  const _LayoutChange({
    required this.layout,
    this.didChange = false,
    this.paperChanged = false,
    this.error,
  });

  final Layout layout;
  final bool didChange;

  /// The sheet size or plot rotation changed, which changes the view frame.
  final bool paperChanged;
  final String? error;
}

class _WindowChange {
  const _WindowChange({this.bounds, this.error});

  final Bounds2? bounds;
  final String? error;
}
