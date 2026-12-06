import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';

import '../../models/command_input.dart';
import '../../models/command_session.dart';
import 'operation.dart';

/// Collects an interactive `points` declaration before one submit.
///
/// The command session stays on that declaration until [finish] hands it the
/// whole run. Any command that marks its `points` input interactive gets this
/// loop, so LINE, POLYLINE, SPLINE, LEADER and later COPY destinations all
/// share one collector.
class PointRunOperation implements CanvasOperation, CommandTextSink {
  PointRunOperation();

  late final CanvasContext _context;
  late final InputDecl _decl;
  late final List<InputDecl> _spec;

  final List<Vec2> _points = [];
  PointPromptTool? _tool;
  int _generation = 0;
  bool _started = false;
  bool _done = false;

  bool get _hasClose => _spec.any((input) => input.name == 'closed');

  /// A line needs three points before closing makes a shape; a polyline can
  /// close with two.
  int get _minClosePoints =>
      _spec.any((input) => input.name == 'start') ? 3 : 2;

  bool get _canClose => _hasClose && _points.length >= _minClosePoints;

  /// A points array that may legitimately stay empty, such as COPY's extra
  /// destinations or INSERT's extra placements.
  bool get _allowsEmpty => _decl.allowsEmpty;

  @override
  void sync(CanvasContext context, CommandSessionModel state) {
    if (_started || _done) return;
    final decl = state.current;
    if (decl == null || decl.kind != InputKind.points) return;
    _started = true;
    _context = context;
    _decl = decl;
    _spec = context.session.definition.inputs;
    if (decl.name == 'vertices') {
      // LINE already picked its start and end; the vertex run continues from
      // them. Other points declarations start empty.
      _points.addAll([
        ?state.values?.value<Vec2>('start'),
        ?state.values?.value<Vec2>('end'),
      ]);
    }
    _startTool();
  }

  void _startTool() {
    final generation = ++_generation;
    final tool = PointPromptTool(
      message: _points.isEmpty
          ? _context.l10n.prompt_specify_first_point
          : _context.l10n.prompt_specify_next_point_esc,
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
    tool.hover = _context.tools.hoverPoint;
    _context.tools.push(tool);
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
    if (tool != null &&
        identical(_context.tools.activeTool, tool) &&
        !tool.isComplete) {
      _context.tools.cancel();
    }
  }

  void _add(Vec2 point) {
    _points.add(point);
    _startTool();
  }

  @override
  bool get acceptsText => true;

  @override
  bool get canFinish => _points.length >= (_allowsEmpty ? 0 : 2);

  @override
  Future<String?> submitText(String raw) async {
    final text = raw.trim();
    if (text.isEmpty) {
      if (canFinish) {
        finish();
        return null;
      }
      return 'Pick at least two points.';
    }
    final lower = text.toLowerCase();
    if (lower == 'undo' || lower == _context.l10n.undo.toLowerCase()) {
      undo();
      return null;
    }
    if (lower == 'close' || lower == _context.l10n.close.toLowerCase()) {
      if (!_canClose) {
        return 'Close needs at least $_minClosePoints points.';
      }
      _submit(closed: true);
      return null;
    }
    if (lower == 'finish' || lower == _context.l10n.finish.toLowerCase()) {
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
    if (_started) {
      _cancelTool();
      _context.session.cancel();
    }
  }

  void _submit({bool closed = false}) {
    if (_done) return;
    if (_points.length < 2 && !_allowsEmpty) {
      cancel();
      return;
    }
    _done = true;
    _generation++;
    _cancelTool();
    _context.session.submit({
      _decl.name: List<Vec2>.unmodifiable(_points),
      if (_hasClose) 'closed': closed,
    });
  }

  @override
  void dispose() {
    if (_done) return;
    _done = true;
    _generation++;
    if (_started) _cancelTool();
  }
}
