import 'dart:async';
import 'dart:math' as math;

import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../commands/clipboard/capture.dart';
import '../../../l10n/l10n.dart';
import '../../../models/command_input.dart';
import '../../../models/command_session.dart';
import '../../../services/command/command_runs.dart';
import '../../../services/command/command_session.dart';
import '../../../services/workspace.dart';

/// Drives the canvas tool for the active tab's command input.
///
/// The session owns values and publishes the current declaration. This widget
/// only renders the matching input surface and sends one answer back. A
/// command with a loop the declaration cannot express, such as LINE, gets one
/// adapter here; everything else uses the generic surface.
class CommandCanvasPresenter extends ConsumerStatefulWidget {
  const CommandCanvasPresenter({
    super.key,
    required this.tabId,
    required this.tools,
    required this.session,
  });

  final String tabId;
  final ToolController tools;
  final DocumentSession session;

  @override
  ConsumerState<CommandCanvasPresenter> createState() =>
      _CommandCanvasPresenterState();
}

class _CommandCanvasPresenterState
    extends ConsumerState<CommandCanvasPresenter> {
  PointPromptTool? _pointTool;
  WindowPromptTool? _windowTool;
  SelectionWatcher? _selection;
  PointRunAdapter? _pointRun;
  String? _token;
  int _generation = 0;

  CommandSession? get _session =>
      ref.read(commandRunsProvider).sessionIfAny(widget.tabId);

  @override
  void dispose() {
    _generation++;
    _cancelTool();
    _endSelection();
    _pointRun?.dispose();
    super.dispose();
  }

  void _cancelTool() {
    final point = _pointTool;
    _pointTool = null;
    if (point != null &&
        identical(widget.tools.activeTool, point) &&
        !point.isComplete) {
      widget.tools.cancel();
    }
    final window = _windowTool;
    _windowTool = null;
    if (window != null &&
        identical(widget.tools.activeTool, window) &&
        !window.isComplete) {
      widget.tools.cancel();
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
    _pointRun?.dispose();
    _pointRun = null;
    _token = null;
    final tab = _tab;
    if (identical(tab?.commandTextSink, _pointRun)) {
      tab!.commandTextSink = null;
    }
  }

  DocumentTab? get _tab => ref
      .read(workspaceNotifierProvider.notifier)
      .tabs
      .where((tab) => tab.session.id == widget.tabId)
      .firstOrNull;

  void _sync(CommandSessionModel state) {
    final commandId = state.commandId;
    if (state.current == null) {
      _clear();
      return;
    }

    if (_isPointRunCommand(commandId)) {
      _syncPointRun(state);
      return;
    }

    _pointRun?.dispose();
    _pointRun = null;

    final decl = state.current!;
    switch (decl.kind) {
      case InputKind.point:
        _syncPoint(state, decl, commandId);
      case InputKind.distance:
        _syncDistance(state, decl, commandId);
      case InputKind.window:
        _syncWindow(state, decl);
      case InputKind.selection:
        _syncSelection(state, decl);
      default:
        _clear();
    }
  }

  bool _isPointRunCommand(String? id) =>
      id == 'draw.line' || id == 'draw.polyline' || id == 'draw.spline';

  void _syncPointRun(CommandSessionModel state) {
    final commandId = state.commandId!;
    final existing = _pointRun;
    if (existing != null && existing.commandId == commandId) return;
    _cancelTool();
    _endSelection();
    existing?.dispose();
    final adapter = PointRunAdapter(
      commandId: commandId,
      state: state,
      tools: widget.tools,
      session: _session!,
      l10n: context.l10n,
    );
    _pointRun = adapter;
    final tab = _tab;
    if (tab != null) tab.commandTextSink = adapter;
    adapter.start();
  }

  void _syncPoint(
    CommandSessionModel state,
    InputDecl decl,
    String? commandId,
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
      preview: _previewFor(commandId, state, decl),
    );
    _pointTool = tool;
    tool.hover = widget.tools.hoverPoint;
    widget.tools.push(tool);
    tool.result.then(
      (point) {
        if (!mounted || generation != _generation) return;
        _session?.add(point);
      },
      onError: (Object _) {
        if (!mounted || generation != _generation) return;
        _session?.cancel();
      },
    );
  }

  void _syncDistance(
    CommandSessionModel state,
    InputDecl decl,
    String? commandId,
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
      preview: _previewFor(commandId, state, decl),
    );
    _pointTool = tool;
    tool.hover = widget.tools.hoverPoint;
    widget.tools.push(tool);
    tool.result.then(
      (point) {
        if (!mounted || generation != _generation) return;
        _session?.add(anchor.distanceTo(point));
      },
      onError: (Object _) {
        if (!mounted || generation != _generation) return;
        _session?.cancel();
      },
    );
  }

  void _syncWindow(CommandSessionModel state, InputDecl decl) {
    final token = 'window|${decl.name}';
    if (token == _token) return;
    _resetForNewInput();
    _token = token;
    final generation = _generation;
    final tool = WindowPromptTool(message: _promptFor(decl));
    _windowTool = tool;
    widget.tools.push(tool);
    tool.result.then(
      (bounds) {
        if (!mounted || generation != _generation) return;
        _session?.add(bounds);
      },
      onError: (Object _) {
        if (!mounted || generation != _generation) return;
        _session?.cancel();
      },
    );
  }

  void _syncSelection(CommandSessionModel state, InputDecl decl) {
    final token = 'selection|${decl.name}';
    if (token == _token) return;
    _resetForNewInput();
    _token = token;
    _cancelTool();
    final selection = SelectionWatcher(
      session: widget.session,
      tools: widget.tools,
    );
    _selection = selection;
    selection.start();
  }

  void _resetForNewInput() {
    _generation++;
    _cancelTool();
    _endSelection();
  }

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

  PreviewBuilder? _previewFor(
    String? commandId,
    CommandSessionModel state,
    InputDecl decl,
  ) {
    if (commandId == 'edit.pasteClip' || commandId == 'edit.pasteBlock') {
      final clip = ref.read(workspaceNotifierProvider.notifier).clipboard.clip;
      if (clip == null || clip.isEmpty) return null;
      final shapes = pastePreviewShapes(clip);
      final base = clip.basePoint;
      return (cursor) => [
        for (final shape in shapes) shape.translated(cursor - base),
      ];
    }
    if (decl.kind != InputKind.distance) return null;
    final from = decl.from;
    final anchor = from == null ? null : state.values?.value<Vec2>(from);
    if (anchor == null) return null;
    if (commandId == 'draw.circle') {
      return (cursor) => [
        OverlayArc(center: anchor, radius: anchor.distanceTo(cursor)),
        OverlayLine(anchor, cursor),
      ];
    }
    return (cursor) => [OverlayLine(anchor, cursor)];
  }

  String _promptFor(InputDecl decl) {
    final prompt = decl.prompt;
    if (prompt != null && prompt.isNotEmpty) return prompt;
    if (decl.description.isNotEmpty) return '${decl.description}:';
    return '${decl.name}:';
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(commandViewProvider(widget.tabId));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sync(state);
    });
    return const SizedBox.shrink();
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

/// Collects a point run for LINE, PLYLINE and SPLINE before one submit.
///
/// The adapter owns the local vertices and the canvas tool. The command
/// session stays on the first declared input until [finish] hands it every
/// declared value and extra at once.
class PointRunAdapter implements CommandTextSink {
  PointRunAdapter({
    required this.commandId,
    required this.state,
    required this.tools,
    required this.session,
    required this.l10n,
  }) : _spec = session.definition.inputs;

  final String commandId;
  final CommandSessionModel state;
  final ToolController tools;
  final CommandSession session;
  final AppLocalizations l10n;
  final List<InputDecl> _spec;

  final List<Vec2> _points = [];
  PointPromptTool? _tool;
  int _generation = 0;
  bool _done = false;

  bool get _closeable => commandId != 'draw.line' || _points.length >= 3;

  void start() {
    final initial = [
      ?state.values?.value<Vec2>('start'),
      ?state.values?.value<Vec2>('end'),
    ];
    _points.addAll(initial);
    _startTool();
  }

  void _startTool() {
    final generation = ++_generation;
    final tool = PointPromptTool(
      message: _points.isEmpty
          ? l10n.prompt_specify_first_point
          : l10n.prompt_specify_next_point_esc,
      anchor: _points.isEmpty ? null : _points.last,
      markers: List.of(_points),
      preview: _points.isEmpty
          ? null
          : (cursor) => [
              if (_points.length > 1) OverlayPolyline(List.of(_points)),
              OverlayLine(_points.last, cursor),
            ],
    );
    _tool = tool;
    tool.hover = tools.hoverPoint;
    tools.push(tool);
    tool.result.then(
      (point) {
        if (_done || generation != _generation) return;
        _add(point);
      },
      onError: (Object _) {
        if (_done || generation != _generation) return;
        cancel();
      },
    );
  }

  void _cancelTool() {
    final tool = _tool;
    _tool = null;
    if (tool != null && identical(tools.activeTool, tool) && !tool.isComplete) {
      tools.cancel();
    }
  }

  void _add(Vec2 point) {
    _points.add(point);
    _startTool();
  }

  @override
  bool get acceptsText => true;

  @override
  bool get canFinish => _points.length >= 2;

  @override
  Future<String?> submitText(String raw) async {
    final text = raw.trim();
    if (text.isEmpty) {
      if (_points.length >= 2) {
        finish();
        return null;
      }
      return 'Pick at least two points.';
    }
    final lower = text.toLowerCase();
    if (lower == 'undo' || lower == l10n.undo.toLowerCase()) {
      undo();
      return null;
    }
    if (lower == 'close' || lower == l10n.close.toLowerCase()) {
      if (!_closeable) return 'Close needs at least three points.';
      _submit(closed: true);
      return null;
    }
    if (lower == 'finish' || lower == l10n.finish.toLowerCase()) {
      if (!canFinish) return 'Pick at least two points.';
      finish();
      return null;
    }
    final point = CoordinateParser.parse(
      text,
      base: _points.isEmpty ? null : _points.last,
    );
    if (point == null) return 'Use x,y or click the drawing.';
    _add(point);
    return null;
  }

  @override
  void finish() => _submit();

  @override
  bool undo() {
    if (_points.isEmpty) return false;
    _points.removeLast();
    _startTool();
    return true;
  }

  @override
  void cancel() {
    if (_done) return;
    _done = true;
    _generation++;
    _cancelTool();
    session.cancel();
  }

  void _submit({bool closed = false}) {
    if (_done) return;
    if (_points.length < 2) {
      cancel();
      return;
    }
    _done = true;
    _generation++;
    _cancelTool();
    final points = List<Vec2>.unmodifiable(_points);
    final values = <String, Object?>{};
    var index = 0;
    for (final input in _spec) {
      if (input.kind != InputKind.point) continue;
      values[input.name] = index == 0 ? points.first : points.last;
      index++;
    }
    final pointsKey = _spec.any((input) => input.name == 'vertices')
        ? 'vertices'
        : 'points';
    session.submit({
      ...values,
      pointsKey: points,
      if (_spec.any((input) => input.name == 'closed')) 'closed': closed,
    });
  }

  void dispose() {
    if (_done) return;
    _done = true;
    _generation++;
    _cancelTool();
  }
}
