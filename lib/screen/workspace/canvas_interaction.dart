import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/command_interaction.dart';
import '../../services/command/interaction.dart';
import '../commands/interaction_policy.dart';
import '../widgets/interaction/selection_step.dart';

/// Drives the canvas tool for the interaction the active tab is answering.
///
/// It renders nothing: the state decides whether a point, distance, angle,
/// selection, window or run is being asked, and the tool only produces the
/// event that writes back.
class CanvasInteractionSurface extends ConsumerStatefulWidget {
  const CanvasInteractionSurface({
    super.key,
    required this.tabId,
    required this.tools,
  });

  final String tabId;
  final ToolController tools;

  @override
  ConsumerState<CanvasInteractionSurface> createState() =>
      _CanvasInteractionSurfaceState();
}

class _CanvasInteractionSurfaceState
    extends ConsumerState<CanvasInteractionSurface> {
  PointPromptTool? _tool;
  SelectionStep? _selection;
  String? _token;
  int _generation = 0;

  @override
  void dispose() {
    _generation++;
    _cancelTool();
    _endSelection();
    super.dispose();
  }

  void _cancelTool() {
    final tool = _tool;
    _tool = null;
    if (tool != null &&
        identical(widget.tools.activeTool, tool) &&
        !tool.isComplete) {
      widget.tools.cancel();
    }
  }

  void _endSelection() {
    final step = _selection;
    _selection = null;
    step?.end();
  }

  void _clear() {
    _generation++;
    _cancelTool();
    _endSelection();
    _token = null;
  }

  void _sync(InteractionModel? model) {
    if (model == null) {
      _clear();
      return;
    }
    switch (model) {
      case SelectionInteractionModel():
        _syncSelection(model);
      case PointInteractionModel():
      case DistanceInteractionModel():
      case AngleInteractionModel():
      case WindowInteractionModel():
      case PointRunInteractionModel():
        _syncPoint(model);
      default:
        _clear();
    }
  }

  void _syncSelection(SelectionInteractionModel model) {
    final token =
        '${model.runtimeType}|${model.header.step.name}|${model.single}';
    if (token == _token) return;
    _generation++;
    final generation = _generation;
    _cancelTool();
    _endSelection();
    _token = token;
    final policy = interactionPolicyFor(model.header.commandId);
    late final SelectionStep step;
    step = SelectionStep(
      session: widget.tools.session,
      tools: widget.tools,
      mode: model.single ? SelectionMode.single : SelectionMode.multiple,
      minCount: model.minCount,
      filter: policy?.filter?.call(model.header),
      onChanged: (_) {
        if (!mounted || generation != _generation) return;
        ref
            .read(tabInteractionProvider(widget.tabId).notifier)
            .selectionChanged(step.acceptedIds, step.canAccept);
      },
    );
    _selection = step;
    step.start();
    step.result.then((ids) {
      if (!mounted || generation != _generation) return;
      ref.read(tabInteractionProvider(widget.tabId).notifier).accept(ids);
    });
  }

  void _syncPoint(InteractionModel model) {
    final anchor = switch (model) {
      PointInteractionModel(:final anchor) => anchor,
      DistanceInteractionModel(:final anchor) => anchor,
      AngleInteractionModel(:final anchor) => anchor,
      WindowInteractionModel(:final first) => first,
      PointRunInteractionModel(:final points) =>
        points.isEmpty ? null : points.last,
      _ => null,
    };
    final markers = switch (model) {
      PointInteractionModel(:final markers) => markers,
      DistanceInteractionModel(:final markers) => markers,
      AngleInteractionModel(:final markers) => markers,
      PointRunInteractionModel(:final points) => points,
      _ => const <Vec2>[],
    };
    final token =
        '${model.runtimeType}|${model.header.step.name}|$anchor|${markers.length}';
    if (token == _token) return;
    _generation++;
    final generation = _generation;
    _cancelTool();
    _endSelection();
    _token = token;
    final policy = interactionPolicyFor(model.header.commandId);
    final tool = PointPromptTool(
      message: model.header.prompt,
      anchor: anchor,
      markers: markers,
      preview: policy?.preview == null
          ? null
          : (cursor) => policy!.preview!(model, cursor),
    );
    _tool = tool;
    widget.tools.push(tool);
    tool.result.then(
      (point) {
        if (!mounted || generation != _generation) return;
        ref.read(tabInteractionProvider(widget.tabId).notifier).pick(point);
      },
      onError: (Object _) {
        if (!mounted || generation != _generation) return;
        ref.read(tabInteractionProvider(widget.tabId).notifier).cancel();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final model = ref.watch(tabInteractionProvider(widget.tabId));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sync(model);
    });
    return const SizedBox.shrink();
  }
}
