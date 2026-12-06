import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';

import '../../../../models/command_input.dart';
import '../../../../models/command_session.dart';
import '../../operation.dart';

/// Collects a point run before one submit.
///
/// The adapter owns the local vertices and the canvas tool. The command
/// session stays on the first declared input until [finish] hands it every
/// declared value at once.
class PointRunOperation implements CanvasOperation, CommandTextSink {
  PointRunOperation({this.minClosePoints = 2});

  /// Fewest points that can be closed into a shape.
  final int minClosePoints;

  late final CanvasContext _context;
  late final List<InputDecl> _spec;

  final List<Vec2> _points = [];
  PointPromptTool? _tool;
  int _generation = 0;
  bool _started = false;
  bool _done = false;

  bool get _canClose =>
      _spec.any((input) => input.name == 'closed') &&
      _points.length >= minClosePoints;

  @override
  void sync(CanvasContext context, CommandSessionModel state) {
    if (_started || _done) return;
    _started = true;
    _context = context;
    _spec = context.session.definition.inputs;
    _points.addAll([
      ?state.values?.value<Vec2>('start'),
      ?state.values?.value<Vec2>('end'),
    ]);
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
    if (lower == 'undo' || lower == _context.l10n.undo.toLowerCase()) {
      undo();
      return null;
    }
    if (lower == 'close' || lower == _context.l10n.close.toLowerCase()) {
      if (!_canClose) {
        return 'Close needs at least $minClosePoints points.';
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
    _context.session.submit({
      ...values,
      pointsKey: points,
      if (_spec.any((input) => input.name == 'closed')) 'closed': closed,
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
