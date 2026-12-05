import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command_base.dart';
import 'layout_helpers.dart';

const _category = 'Output';

/// Edits one layout: name, sheet size, plot placement and active state.
///
/// This replaces `layout.rename`, `layout.set` and `layout.pagesetup`. Only
/// [makeActive] switches without a transaction; every property change is one
/// undo step.
class LayoutUpdateCommand extends FanCadCommand {
  const LayoutUpdateCommand();

  @override
  String get id => 'layout.update';
  @override
  String get title => 'Edit Layout';
  @override
  String get category => _category;
  @override
  String get description =>
      'Renames a paper layout, changes its sheet size or plot placement, or '
      'switches the active layout. Model can be activated but not resized.';
  @override
  List<ParamSpec> get params => const [
    ParamSpec(
      name: 'name',
      type: ParamType.text,
      description: 'Layout to edit. Defaults to the current paper tab.',
      required: false,
    ),
    ParamSpec(name: 'newName', type: ParamType.text, required: false),
    ParamSpec(name: 'width', type: ParamType.distance, required: false),
    ParamSpec(name: 'height', type: ParamType.distance, required: false),
    ParamSpec(name: 'rotation', type: ParamType.angle, required: false),
    ParamSpec(name: 'corner1', type: ParamType.point, required: false),
    ParamSpec(name: 'corner2', type: ParamType.point, required: false),
    ParamSpec(name: 'window', type: ParamType.boolean, required: false),
    ParamSpec(name: 'scale', type: ParamType.distance, required: false),
    ParamSpec(name: 'fit', type: ParamType.boolean, required: false),
    ParamSpec(name: 'offset', type: ParamType.point, required: false),
    ParamSpec(name: 'makeActive', type: ParamType.boolean, required: false),
  ];

  @override
  Future<CommandResult> run(CommandContext context) async {
    var requested = context.args.text('name')?.trim() ?? '';
    if (requested.isEmpty) requested = context.document.activeLayoutName;
    final source = layoutNamed(context.document, requested);
    if (source == null) {
      return CommandResult.failed('No layout named $requested');
    }

    final makeActive = context.args.boolean('makeActive') ?? false;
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
        ].any(context.args.has)) {
      return const CommandResult.failed('Model has no paper size.');
    }
    final requestedName = context.args.text('newName')?.trim() ?? '';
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

    final changed = _changedLayout(context, source);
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

    final maximized = context.services.maximizedLayout(context.session);
    if (rename && maximized == source.name) {
      context.services.setMaximizedViewport(
        context.session,
        layout: newName,
        index: context.services.maximizedViewport(context.session),
      );
    }
    if (switchAfterCommit) {
      _activate(context, newName);
    } else {
      context.services.invalidate();
      if (wasActive && changed.paperChanged) context.services.zoomTo(null);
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
    context.services.setMaximizedViewport(context.session);
    context.services.invalidate();
    context.services.zoomTo(null);
  }

  _LayoutChange _changedLayout(CommandContext context, Layout layout) {
    if (layout.isModelSpace) return _LayoutChange(layout: layout);
    final width = context.args.number('width') ?? layout.paperWidth;
    final height = context.args.number('height') ?? layout.paperHeight;
    if (width <= 0 || height <= 0) {
      return _LayoutChange(
        layout: layout,
        error: 'The sheet needs a positive size.',
      );
    }
    final rotationArg =
        context.args.number('rotation') ?? context.args.integer('rotation');
    final rotation = rotationArg == null
        ? layout.plotRotation
        : Layout.normalizePlotRotation(rotationArg);
    final window = _plotWindow(context, layout);
    if (window.error != null) {
      return _LayoutChange(layout: layout, error: window.error);
    }
    final clearWindow = context.args.boolean('window') == false;
    final fit = context.args.boolean('fit') ?? layout.plotFit;
    final scale = context.args.number('scale') ?? layout.plotScale;
    if (!fit && scale <= 0) {
      return _LayoutChange(
        layout: layout,
        error: 'Plot scale must be positive.',
      );
    }
    final offset = context.args.point('offset');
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

  static _WindowChange _plotWindow(CommandContext context, Layout layout) {
    if (context.args.boolean('window') == false) {
      return const _WindowChange();
    }
    final first = context.args.point('corner1');
    final second = context.args.point('corner2');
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
