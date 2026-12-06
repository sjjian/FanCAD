import 'package:fancad_core/fancad_core.dart';

import 'command_input.dart';

/// Answers from [primary] first, then hands the leftover prompt to a person.
///
/// This is how an assistant turn that omitted a point becomes a canvas pick
/// instead of a cancelled tool call. [fallbackOf] is lazy: a headless run that
/// never needs a person does not construct the interactive input.
class FallbackCommandInput extends CommandInput {
  FallbackCommandInput({required this.primary, required this.fallbackOf});

  final CommandInput primary;
  final CommandInput Function() fallbackOf;

  CommandInput? _fallback;
  var _answeredPointFromArgs = false;

  CommandInput get _next => _fallback ??= fallbackOf();

  @override
  bool get isInteractive => _fallback?.isInteractive ?? false;

  @override
  bool get canHandOff => true;

  @override
  bool get isCancelled =>
      primary.isCancelled || (_fallback?.isCancelled ?? false);

  @override
  Vec2? get lastPick => _fallback?.lastPick ?? primary.lastPick;

  @override
  void cancel() {
    primary.cancel();
    _fallback?.cancel();
  }

  @override
  Future<T?> ask<T>(InputSpec<T> spec) async {
    if (spec is PointOrKeywordInputSpec) {
      return await _pointOrKeyword(spec as PointOrKeywordInputSpec) as T?;
    }
    if (spec is PointInputSpec) {
      final pointSpec = spec as PointInputSpec;
      if (pointSpec.emptyPolicy == InputEmptyPolicy.finish ||
          pointSpec.emptyPolicy == InputEmptyPolicy.acceptNull) {
        return await primary.ask(pointSpec) as T?;
      }
      return await _orFallback(pointSpec) as T?;
    }
    if (spec is SelectionInputSpec) {
      // Object identity stays on pins / explicit ids. A missing selection
      // must fail, not become a canvas pick of everything in view.
      return primary.ask(spec);
    }
    if (spec is ConfirmInputSpec) {
      return primary.ask(spec);
    }
    return _orFallback(spec);
  }

  Future<T?> _orFallback<T>(InputSpec<T> spec) async {
    final live = _fallback;
    if (live != null) return live.ask(spec);
    try {
      return await primary.ask(spec);
    } on CommandCancelled {
      return _next.ask(spec);
    }
  }

  Future<PointOrKeyword?> _pointOrKeyword(PointOrKeywordInputSpec spec) async {
    final live = _fallback;
    if (live != null) return live.ask(spec);
    try {
      final result = await primary.ask(spec);
      if (result != null) {
        _answeredPointFromArgs = true;
        return result;
      }
    } on CommandCancelled {
      return _next.ask(spec);
    }
    // LINE extra vertices after start/end from args: null means done.
    // PLINE with no points array: null means take over the crosshair.
    if (_answeredPointFromArgs) return null;
    return _next.ask(spec);
  }

  @override
  void write(String message) {
    primary.write(message);
    _fallback?.write(message);
  }

  @override
  void status(String message) {
    primary.status(message);
    _fallback?.status(message);
  }

  @override
  void setPreview(PreviewBuilder? builder) {
    primary.setPreview(builder);
    _fallback?.setPreview(builder);
  }

  @override
  void setMarkers(List<Vec2> points) {
    primary.setMarkers(points);
    _fallback?.setMarkers(points);
  }
}
