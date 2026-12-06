import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';

import '../../models/command_session.dart';
import 'operation.dart';

/// The generic canvas surface for a command whose whole interaction is
/// described by its [InputDecl] list.
///
/// It handles one declaration at a time: a point, a point measured from an
/// earlier anchor, a window, or the live selection. The feedback each step
/// draws comes from [CommandDefinition.preview], so the command owns it and
/// this surface only supplies the cursor. A command whose gesture cannot be
/// expressed as one declaration at a time uses a dedicated operation instead.
class DeclaredInputsOperation implements CanvasOperation {
  PointPromptTool? _pointTool;
  WindowPromptTool? _windowTool;
  PreviewHoldTool? _holdTool;
  SelectionWatcher? _selection;
  ToolController? _tools;
  String? _token;
  int _generation = 0;
  bool _disposed = false;

  @override
  void sync(CanvasContext context, CommandSessionModel state) {
    if (_disposed) return;
    _tools = context.tools;
    final current = state.current;
    if (current == null) {
      _clear();
      return;
    }
    final commandId = state.commandId ?? '';
    switch (current.kind) {
      case InputKind.point:
        _syncPoint(context, state, current, commandId);
      case InputKind.distance:
        _syncDistance(context, state, current, commandId);
      case InputKind.window:
        _syncWindow(context, current);
      case InputKind.selection:
      case InputKind.entity:
        _syncSelection(context, current);
      default:
        _syncHold(context, state, current, commandId);
    }
  }

  void _syncPoint(
    CanvasContext context,
    CommandSessionModel state,
    InputDecl decl,
    String commandId,
  ) {
    final anchor = _anchorOf(state, decl);
    final token = 'point|${decl.name}|$anchor|$commandId';
    if (token == _token) return;
    _resetForNewInput();
    _token = token;
    final generation = _generation;
    final tool = PointPromptTool(
      message: _promptFor(decl),
      anchor: anchor,
      markers: _markersFor(state, decl),
      preview: _previewFor(context, state, decl),
    );
    _pointTool = tool;
    tool.hover = context.tools.hoverPoint;
    context.tools.push(tool);
    tool.result.then(
      (point) {
        if (_disposed || generation != _generation) return;
        context.session.add(point);
      },
      onError: (Object _) {
        if (_disposed || generation != _generation) return;
        context.session.cancel();
      },
    );
  }

  void _syncDistance(
    CanvasContext context,
    CommandSessionModel state,
    InputDecl decl,
    String commandId,
  ) {
    final anchor = _anchorOf(state, decl);
    if (anchor == null) {
      _clear();
      return;
    }
    final token = 'distance|${decl.name}|$anchor|$commandId';
    if (token == _token) return;
    _resetForNewInput();
    _token = token;
    final generation = _generation;
    final tool = PointPromptTool(
      message: _promptFor(decl),
      anchor: anchor,
      markers: _markersFor(state, decl),
      preview: _previewFor(context, state, decl),
    );
    _pointTool = tool;
    tool.hover = context.tools.hoverPoint;
    context.tools.push(tool);
    tool.result.then(
      (point) {
        if (_disposed || generation != _generation) return;
        context.session.add(anchor.distanceTo(point));
      },
      onError: (Object _) {
        if (_disposed || generation != _generation) return;
        context.session.cancel();
      },
    );
  }

  void _syncWindow(CanvasContext context, InputDecl decl) {
    final token = 'window|${decl.name}';
    if (token == _token) return;
    _resetForNewInput();
    _token = token;
    final generation = _generation;
    final tool = WindowPromptTool(message: _promptFor(decl));
    _windowTool = tool;
    context.tools.push(tool);
    tool.result.then(
      (bounds) {
        if (_disposed || generation != _generation) return;
        context.session.add(bounds);
      },
      onError: (Object _) {
        if (_disposed || generation != _generation) return;
        context.session.cancel();
      },
    );
  }

  void _syncSelection(CanvasContext context, InputDecl decl) {
    final token = 'selection|${decl.name}';
    if (token == _token) return;
    _resetForNewInput();
    _token = token;
    _cancelTool();
    final selection = SelectionWatcher(
      session: context.document,
      tools: context.tools,
    );
    _selection = selection;
    selection.start();
  }

  /// Keeps a typed step's preview alive while the command line collects it.
  ///
  /// Angle, number, text and confirm answers come from the command line, so
  /// the canvas would otherwise go blank between two picks. A command that
  /// returns a preview for such a step gets a passive tool that only tracks
  /// the cursor.
  void _syncHold(
    CanvasContext context,
    CommandSessionModel state,
    InputDecl decl,
    String commandId,
  ) {
    final preview = _previewFor(context, state, decl);
    if (preview == null) {
      _clear();
      return;
    }
    final token = 'hold|${decl.name}|$commandId';
    if (token == _token) return;
    _resetForNewInput();
    _token = token;
    final tool = PreviewHoldTool(
      message: _promptFor(decl),
      preview: preview,
      markers: _markersFor(state, decl),
    );
    _holdTool = tool;
    tool.hover = context.tools.hoverPoint;
    context.tools.push(tool);
  }

  /// The feedback the command itself asks for at this step.
  PreviewBuilder? _previewFor(
    CanvasContext context,
    CommandSessionModel state,
    InputDecl decl,
  ) => context.session.definition.preview(
    context.drawing,
    state.values ?? const CommandParams(),
    decl,
  );

  Vec2? _anchorOf(CommandSessionModel state, InputDecl decl) {
    final from = decl.from;
    if (from == null) return null;
    return state.values?.value<Vec2>(from);
  }

  List<Vec2> _markersFor(CommandSessionModel state, InputDecl decl) {
    final from = decl.from;
    if (from == null) return const [];
    final value = state.values?.value<Vec2>(from);
    return value == null ? const [] : [value];
  }

  String _promptFor(InputDecl decl) {
    final prompt = decl.prompt;
    if (prompt != null && prompt.isNotEmpty) return prompt;
    if (decl.description.isNotEmpty) return '${decl.description}:';
    return '${decl.name}:';
  }

  void _resetForNewInput() {
    _generation++;
    _cancelTool();
    _endSelection();
  }

  void _cancelTool() {
    final tools = _tools;
    final point = _pointTool;
    _pointTool = null;
    if (tools != null &&
        point != null &&
        identical(tools.activeTool, point) &&
        !point.isComplete) {
      tools.cancel();
    }
    final window = _windowTool;
    _windowTool = null;
    if (tools != null &&
        window != null &&
        identical(tools.activeTool, window) &&
        !window.isComplete) {
      tools.cancel();
    }
    final hold = _holdTool;
    _holdTool = null;
    if (tools != null && hold != null && identical(tools.activeTool, hold)) {
      tools.cancel();
    }
  }

  void _endSelection() {
    _selection?.end();
    _selection = null;
  }

  void _clear() {
    _generation++;
    _cancelTool();
    _endSelection();
    _token = null;
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _generation++;
    _cancelTool();
    _endSelection();
  }
}

/// Watches the live selection for a selection step.
///
/// Enter is handled by the workspace, which asks the session to add the ids.
/// The watcher only makes objects read-only while the step waits and restores
/// the default tool afterwards.
class SelectionWatcher {
  SelectionWatcher({required this.session, required this.tools});

  final DocumentSession session;
  final ToolController tools;
  bool _started = false;
  bool _ended = false;

  void start() {
    if (_started) return;
    _started = true;
    final tool = tools.defaultTool;
    if (tool is SelectionTool) {
      tool.readOnly = true;
      if (!tools.isDisposed) tools.requestRepaint();
    }
  }

  void end() {
    if (_ended) return;
    _ended = true;
    final tool = tools.defaultTool;
    if (tool is SelectionTool) {
      tool.readOnly = false;
      if (!tools.isDisposed) tools.requestRepaint();
    }
  }
}
