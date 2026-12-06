import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../l10n/l10n.dart';
import '../../../models/command_interaction.dart';
import '../../../services/command/command_session.dart';
import '../../../services/command/command_state.dart';
import 'selection_step.dart';

/// The canvas handles an interaction widget needs.
///
/// It deliberately contains no prompt methods: a picker owns its own input and
/// only borrows the tab's tool controller and copy.
class CanvasInteractionHost {
  const CanvasInteractionHost({
    required this.tools,
    required this.l10n,
    this.session,
    this.onPick,
    this.onPointsCollected,
    this.onSelectionChanged,
    this.onSelectionStep,
  });

  final ToolController tools;
  final AppLocalizations l10n;

  /// Drawing behind the tab, for selection filters and entity lookups.
  final DocumentSession? session;

  /// Reports the last point a picker accepted.
  final ValueChanged<Vec2>? onPick;

  /// Reports how many points a continuous picker holds, for progress readouts.
  ///
  /// This is a report sink, not a way to ask: a picker never reads a value back
  /// from it.
  final ValueChanged<int>? onPointsCollected;

  /// Reports the live selection while a selection picker waits.
  final ValueChanged<CommandSelectionView?>? onSelectionChanged;

  /// Reports the live object-selection step.
  final ValueChanged<SelectionStep?>? onSelectionStep;
}

/// A point picker that owns its input.
///
/// The canvas tool and the text field are started together by this widget; no
/// global command prompt is involved. Typing Enter submits, clicking the
/// canvas submits, Escape cancels.
class CanvasPointPicker extends StatefulWidget {
  const CanvasPointPicker({
    super.key,
    required this.tools,
    required this.prompt,
    required this.onDone,
    this.anchor,
    this.finishable = false,
    this.preview,
    this.markers = const [],
  });

  final ToolController tools;
  final String prompt;
  final Vec2? anchor;
  final bool finishable;
  final PreviewBuilder? preview;
  final List<Vec2> markers;
  final ValueChanged<Vec2?> onDone;

  @override
  State<CanvasPointPicker> createState() => _CanvasPointPickerState();
}

class _CanvasPointPickerState extends State<CanvasPointPicker> {
  final TextEditingController _text = TextEditingController();
  final FocusNode _focus = FocusNode(debugLabel: 'point-picker');
  late final PointPromptTool _tool;
  String? _error;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _tool = PointPromptTool(
      message: widget.prompt,
      anchor: widget.anchor,
      preview: widget.preview,
      markers: widget.markers,
    );
    _tool.result.then(
      (point) {
        if (mounted) _finish(point);
      },
      onError: (Object _) {
        if (mounted) _finish(null);
      },
    );
    // Pushing emits a prompt through the tab notifier, which must not happen
    // while the overlay is still building.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.tools.push(_tool);
      _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _cancelTool();
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _cancelTool() {
    if (identical(widget.tools.activeTool, _tool) && !_tool.isComplete) {
      widget.tools.cancel();
    }
  }

  void _submit(String raw) {
    final text = raw.trim();
    if (text.isEmpty) {
      if (widget.finishable) {
        _finish(null);
        return;
      }
      setState(() => _error = 'Enter a coordinate.');
      return;
    }
    final point = CoordinateParser.parse(text, base: widget.anchor);
    if (point == null) {
      setState(() => _error = 'Use x,y or click the drawing.');
      return;
    }
    _finish(point);
  }

  void _finish(Vec2? point) {
    if (_done) return;
    _done = true;
    _cancelTool();
    widget.onDone(point);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 56),
        child: Material(
          elevation: 6,
          borderRadius: BorderRadius.circular(8),
          color: theme.colorScheme.surface,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Focus(
              onKeyEvent: (node, event) {
                if (event is KeyDownEvent &&
                    event.logicalKey == LogicalKeyboardKey.escape) {
                  _finish(null);
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(widget.prompt),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 180,
                    child: TextField(
                      key: const Key('point-picker-field'),
                      controller: _text,
                      focusNode: _focus,
                      autofocus: true,
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'x,y',
                        errorText: _error,
                      ),
                      onSubmitted: _submit,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A distance picker that owns its input.
///
/// Typing a length submits it; clicking the canvas measures from [anchor].
class CanvasDistancePicker extends StatefulWidget {
  const CanvasDistancePicker({
    super.key,
    required this.tools,
    required this.prompt,
    required this.onDone,
    this.anchor,
    this.defaultValue,
    this.preview,
    this.markers = const [],
  });

  final ToolController tools;
  final String prompt;
  final Vec2? anchor;
  final double? defaultValue;
  final PreviewBuilder? preview;
  final List<Vec2> markers;
  final ValueChanged<double?> onDone;

  @override
  State<CanvasDistancePicker> createState() => _CanvasDistancePickerState();
}

class _CanvasDistancePickerState extends State<CanvasDistancePicker> {
  final TextEditingController _text = TextEditingController();
  final FocusNode _focus = FocusNode(debugLabel: 'distance-picker');
  late final PointPromptTool _tool;
  String? _error;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _tool = PointPromptTool(
      message: widget.prompt,
      anchor: widget.anchor,
      preview: widget.preview,
      markers: widget.markers,
    );
    _tool.result.then(
      (point) {
        if (!mounted) return;
        final anchor = widget.anchor;
        _finish(anchor == null ? point.length : anchor.distanceTo(point));
      },
      onError: (Object _) {
        if (mounted) _finish(null);
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.tools.push(_tool);
      _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _cancelTool();
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _cancelTool() {
    if (identical(widget.tools.activeTool, _tool) && !_tool.isComplete) {
      widget.tools.cancel();
    }
  }

  void _submit(String raw) {
    final text = raw.trim();
    if (text.isEmpty) {
      final fallback = widget.defaultValue;
      if (fallback != null) {
        _finish(fallback);
        return;
      }
      setState(() => _error = 'Enter a distance.');
      return;
    }
    final direct = CoordinateParser.parseDistance(text);
    if (direct != null) {
      _finish(direct);
      return;
    }
    final anchor = widget.anchor;
    final point = CoordinateParser.parse(text, base: anchor);
    if (point != null && anchor != null) {
      _finish(anchor.distanceTo(point));
      return;
    }
    setState(() => _error = 'Enter a number or click the drawing.');
  }

  void _finish(double? value) {
    if (_done) return;
    _done = true;
    _cancelTool();
    widget.onDone(value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 56),
        child: Material(
          elevation: 6,
          borderRadius: BorderRadius.circular(8),
          color: theme.colorScheme.surface,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Focus(
              onKeyEvent: (node, event) {
                if (event is KeyDownEvent &&
                    event.logicalKey == LogicalKeyboardKey.escape) {
                  _finish(null);
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(widget.prompt),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 180,
                    child: TextField(
                      key: const Key('distance-picker-field'),
                      controller: _text,
                      focusNode: _focus,
                      autofocus: true,
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'length',
                        errorText: _error,
                      ),
                      onSubmitted: _submit,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The result of a continuous point run.
class CanvasPointRun {
  const CanvasPointRun(this.points, {this.closed = false});

  final List<Vec2> points;
  final bool closed;

  /// Whether the run has enough vertices for at least one segment.
  bool get drawable => points.length >= 2;
}

/// Collects a connected run of points with its own input.
///
/// The widget owns the whole loop: the canvas tool, the text field, Undo,
/// Close and the markers. Nothing outside it decides when a point lands, so a
/// command that needs a run only composes this widget and reads its result.
class CanvasPointRunPicker extends StatefulWidget {
  const CanvasPointRunPicker({
    super.key,
    required this.tools,
    required this.firstPrompt,
    required this.nextPrompt,
    required this.undoLabel,
    required this.closeLabel,
    required this.finishLabel,
    required this.onDone,
    this.initialPoints = const [],
    this.onPointsChanged,
  });

  final ToolController tools;
  final String firstPrompt;
  final String nextPrompt;
  final String undoLabel;
  final String closeLabel;
  final String finishLabel;

  /// Receives the run, or null when too few points were collected.
  final ValueChanged<CanvasPointRun?> onDone;

  /// Points already known, such as a start point the caller supplied.
  final List<Vec2> initialPoints;

  /// Reports how many vertices the run holds, for progress readouts.
  final ValueChanged<int>? onPointsChanged;

  @override
  State<CanvasPointRunPicker> createState() => _CanvasPointRunPickerState();
}

class _CanvasPointRunPickerState extends State<CanvasPointRunPicker> {
  final TextEditingController _text = TextEditingController();
  final FocusNode _focus = FocusNode(debugLabel: 'point-run-picker');
  final List<Vec2> _points = [];
  PointPromptTool? _tool;
  int _toolGeneration = 0;
  String? _error;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _focus.onKeyEvent = _onKey;
    _points.addAll(widget.initialPoints);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _startTool();
      _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _toolGeneration++;
    _cancelTool();
    _text.dispose();
    _focus.dispose();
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

  void _startTool() {
    final generation = ++_toolGeneration;
    final tool = PointPromptTool(
      message: _points.isEmpty ? widget.firstPrompt : widget.nextPrompt,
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
    // Pushing cancels the previous tool; its cancelled future belongs to an
    // older generation and must not finish the run.
    widget.tools.push(tool);
    tool.result.then(
      (point) {
        if (!mounted || generation != _toolGeneration) return;
        _add(point);
      },
      onError: (Object _) {
        if (!mounted || generation != _toolGeneration) return;
        _finish();
      },
    );
  }

  void _add(Vec2 point) {
    setState(() {
      _points.add(point);
      _error = null;
    });
    widget.onPointsChanged?.call(_points.length);
    _startTool();
  }

  void _undo() {
    if (_points.isEmpty) return;
    setState(() {
      _points.removeLast();
      _error = null;
    });
    widget.onPointsChanged?.call(_points.length);
    _startTool();
  }

  void _finish({bool closed = false}) {
    if (_done) return;
    _done = true;
    _toolGeneration++;
    _cancelTool();
    final points = List<Vec2>.unmodifiable(_points);
    widget.onDone(
      points.length < 2 ? null : CanvasPointRun(points, closed: closed),
    );
  }

  void _submit(String raw) {
    final text = raw.trim();
    if (text.isEmpty) {
      if (_points.length >= 2) {
        _finish();
      } else {
        setState(() => _error = 'Pick at least two points.');
      }
      return;
    }
    final lower = text.toLowerCase();
    if (lower == 'undo' || lower == widget.undoLabel.toLowerCase()) {
      _text.clear();
      _undo();
      return;
    }
    if (lower == 'close' || lower == widget.closeLabel.toLowerCase()) {
      _close();
      return;
    }
    final point = CoordinateParser.parse(
      text,
      base: _points.isEmpty ? null : _points.last,
    );
    if (point == null) {
      setState(() => _error = 'Use x,y or click the drawing.');
      return;
    }
    _text.clear();
    _add(point);
  }

  void _close() {
    if (_points.length < 3) {
      setState(() => _error = 'Close needs at least three points.');
      return;
    }
    _text.clear();
    _finish(closed: true);
  }

  /// Keeps typing in this field after a submit.
  ///
  /// The default done action unfocuses, which would send the next coordinate to
  /// the canvas instead of the field the run is using.
  void _keepFocus() {
    if (!_focus.hasFocus) _focus.requestFocus();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.escape:
        _finish();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.backspace:
        if (_text.text.isEmpty) {
          _undo();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      default:
        return KeyEventResult.ignored;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final prompt = _points.isEmpty ? widget.firstPrompt : widget.nextPrompt;
    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 56),
        child: Material(
          elevation: 6,
          borderRadius: BorderRadius.circular(8),
          color: theme.colorScheme.surface,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(prompt, overflow: TextOverflow.ellipsis),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 180,
                    child: TextField(
                      key: const Key('point-run-field'),
                      controller: _text,
                      focusNode: _focus,
                      autofocus: true,
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'x,y',
                        errorText: _error,
                      ),
                      onSubmitted: _submit,
                      onEditingComplete: _keepFocus,
                    ),
                  ),
                  if (_points.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    TextButton(
                      key: const Key('point-run-undo'),
                      onPressed: _undo,
                      child: Text(widget.undoLabel),
                    ),
                  ],
                  if (_points.length >= 3) ...[
                    const SizedBox(width: 4),
                    TextButton(
                      key: const Key('point-run-close'),
                      onPressed: _close,
                      child: Text(widget.closeLabel),
                    ),
                  ],
                  if (_points.length >= 2) ...[
                    const SizedBox(width: 4),
                    TextButton(
                      key: const Key('point-run-finish'),
                      onPressed: _finish,
                      child: Text(widget.finishLabel),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
