import 'dart:async';
import 'dart:math' as math;

import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';
import '../../../models/command_interaction.dart';

import '../../../l10n/l10n.dart';
import '../../../services/command/command_runs.dart';
import '../../../services/command_line.dart';
import 'canvas_pickers.dart';
import 'input_session.dart';
import 'selection_step.dart';

/// The screen's way of asking for one value.
///
/// Owned by the tab, not by the command: the prompt is offered to the pointer
/// and the keyboard at once, the loser is torn down, and the value comes back
/// as a plain Dart value. Interaction files use it; nothing here knows which
/// command is asking.
class InteractionTools {
  InteractionTools({
    required this.tabId,
    required this.session,
    required this.tools,
    required this.commandLine,
    required this.state,
    this.reportMarkers,
    this.onSelectionChanged,
    this.onPick,
    this.onSelectionStep,
    this.onPointCount,
  });

  /// Drawing tab this prompt belongs to.
  final String tabId;

  /// Document behind the tab, for selection filters and entity lookups.
  final DocumentSession session;

  final ToolController tools;
  final CommandLineNotifier commandLine;

  /// The run-owned prompt state the hub renders.
  final CommandPromptState state;

  /// Mirrors the collected vertices onto the run, so the HUD can count them
  /// and Backspace can undo the last one.
  final void Function(List<Vec2> markers)? reportMarkers;

  /// Reports the live selection while a selection step waits.
  final void Function(CommandSelectionView? selection)? onSelectionChanged;

  /// Reports the last picked point to the tab run.
  final void Function(Vec2 point)? onPick;

  /// Reports the live object-selection step to the tab run.
  final void Function(SelectionStep? step)? onSelectionStep;

  /// Reports how many points a continuous picker holds.
  final void Function(int count)? onPointCount;

  /// Copy for the current UI language.
  AppLocalizations get l10n => commandLine.l10n;

  /// The handles a self-contained interaction widget needs.
  ///
  /// Transitional: registrations that have already moved to the widget
  /// library pass this instead of the prompt methods below.
  CanvasInteractionHost get canvasHost => CanvasInteractionHost(
    tools: tools,
    l10n: l10n,
    session: session,
    onPick: onPick,
    onPointsCollected: onPointCount,
    onSelectionChanged: onSelectionChanged,
    onSelectionStep: onSelectionStep,
  );

  late final InputSession _session = InputSession(
    tabId: tabId,
    commandLine: commandLine,
    state: state,
  );

  /// The object-selection step currently waiting, if any.
  SelectionStep? activeSelectionStep;

  /// The last point picked through this object, for relative entry.
  Vec2? _lastPoint;

  /// The last point picked, for commands that default to it.
  Vec2? get lastPick => _lastPoint;

  /// Waits for a coordinate.
  Future<Vec2?> point({
    required String prompt,
    Vec2? anchor,
    PreviewBuilder? preview,
    List<Vec2> markers = const [],
    bool finishable = false,
  }) async {
    final base = anchor ?? _lastPoint;
    final tool = PointPromptTool(
      message: prompt,
      anchor: base,
      preview: preview,
      markers: markers,
    );
    reportMarkers?.call(markers);
    final finish = finishable ? l10n.finish : null;
    final typed = _session.request(
      PendingEntry(
        message: prompt,
        allowFinish: finish != null,
        keywords: finish == null ? const [] : [finish],
        finishKeywords: finish == null ? const [] : [finish],
        completer: Completer<Object?>(),
        accept: (raw) => CoordinateParser.parse(raw, base: base),
      ),
    );

    final resolved = await _session.race<Vec2>(
      fromPointer: () {
        tools.push(tool);
        return tool.result;
      },
      fromKeyboard: typed,
      convert: (value) => value is Vec2 ? value : null,
      onAbandonPointer: () => _abandon(tool),
    );
    reportMarkers?.call(const []);
    if (resolved != null) {
      _lastPoint = resolved;
      onPick?.call(resolved);
    }
    return resolved;
  }

  /// Waits for a length, typed or picked as a second point.
  Future<double?> distance({
    required String prompt,
    Vec2? anchor,
    PreviewBuilder? preview,
    List<Vec2> markers = const [],
    double? defaultValue,
  }) async {
    final base = anchor ?? _lastPoint;
    final tool = PointPromptTool(
      message: prompt,
      anchor: base,
      preview: preview,
      markers: markers,
    );
    reportMarkers?.call(markers);
    final typed = _session.request(
      PendingEntry(
        message: prompt,
        kind: CommandPromptKind.measure,
        allowEmpty: defaultValue != null,
        completer: Completer<Object?>(),
        accept: (raw) {
          if (raw.trim().isEmpty) return defaultValue;
          final direct = CoordinateParser.parseDistance(raw);
          if (direct != null) return direct;
          final asPoint = CoordinateParser.parse(raw, base: base);
          if (asPoint != null && base != null) {
            return base.distanceTo(asPoint);
          }
          return null;
        },
      ),
    );

    final resolved = await _session.race<double>(
      fromPointer: () {
        tools.push(tool);
        return tool.result.then((picked) {
          _lastPoint = picked;
          return base == null ? picked.length : base.distanceTo(picked);
        });
      },
      fromKeyboard: typed,
      convert: (value) => value is num ? value.toDouble() : null,
      onAbandonPointer: () => _abandon(tool),
    );
    reportMarkers?.call(const []);
    return resolved;
  }

  /// Waits for an angle in degrees. Picking a point measures from [anchor].
  Future<double?> angle({
    required String prompt,
    Vec2? anchor,
    PreviewBuilder? preview,
    List<Vec2> markers = const [],
  }) async {
    final base = anchor ?? _lastPoint;
    final tool = PointPromptTool(
      message: prompt,
      anchor: base,
      preview: preview,
      markers: markers,
    );
    reportMarkers?.call(markers);
    final typed = _session.request(
      PendingEntry(
        message: prompt,
        kind: CommandPromptKind.measure,
        completer: Completer<Object?>(),
        accept: (raw) {
          final radians = CoordinateParser.parseAngle(raw);
          return radians == null ? null : radians * 180 / math.pi;
        },
      ),
    );
    final resolved = await _session.race<double>(
      fromPointer: () {
        tools.push(tool);
        return tool.result.then((picked) {
          _lastPoint = picked;
          final radians = base == null ? picked.angle : (picked - base).angle;
          return radians * 180 / math.pi;
        });
      },
      fromKeyboard: typed,
      convert: (value) => value is num ? value.toDouble() : null,
      onAbandonPointer: () => _abandon(tool),
    );
    reportMarkers?.call(const []);
    return resolved;
  }

  /// Waits for a real number. Empty input accepts [defaultValue].
  Future<double?> number({required String prompt, double? defaultValue}) async {
    final value = await _session.request(
      PendingEntry(
        message: prompt,
        kind: CommandPromptKind.number,
        allowEmpty: defaultValue != null,
        completer: Completer<Object?>(),
        accept: (raw) {
          final text = raw.trim();
          if (text.isEmpty) return defaultValue;
          return CoordinateParser.parseDistance(text);
        },
      ),
    );
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.trim());
    return defaultValue;
  }

  /// Waits for a whole number. Empty input accepts [defaultValue].
  Future<int?> integer({required String prompt, int? defaultValue}) async {
    final value = await _session.request(
      PendingEntry(
        message: prompt,
        kind: CommandPromptKind.number,
        allowEmpty: defaultValue != null,
        completer: Completer<Object?>(),
        accept: (raw) {
          final text = raw.trim();
          if (text.isEmpty) return defaultValue;
          return int.tryParse(text);
        },
      ),
    );
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return defaultValue;
  }

  /// Waits for free text. Empty input accepts [defaultValue].
  Future<String?> text({
    required String prompt,
    String? defaultValue,
    InputCandidates? candidates,
    InputValidator<String>? validator,
  }) async {
    final value = await _session.request(
      PendingEntry(
        message: prompt,
        kind: CommandPromptKind.text,
        allowEmpty: defaultValue != null,
        candidates: candidates,
        rejectMessage: validator == null
            ? null
            : (raw) => validator(raw).error ?? '',
        completer: Completer<Object?>(),
        accept: (raw) {
          final text = raw.trim();
          if (text.isEmpty) return defaultValue;
          if (validator != null) {
            final result = validator(text);
            return result.canAccept ? result.value : null;
          }
          return text;
        },
      ),
    );
    if (value is String) return value;
    return defaultValue;
  }

  /// Waits for one of [options], matched case-insensitively by prefix.
  Future<String?> keyword({
    required String prompt,
    required List<String> options,
    String? defaultValue,
  }) async {
    final value = await _session.request(
      PendingEntry(
        message: defaultValue == null ? prompt : '$prompt <$defaultValue>',
        kind: CommandPromptKind.choice,
        allowEmpty: defaultValue != null,
        keywords: options,
        completer: Completer<Object?>(),
        accept: (raw) {
          final text = raw.trim();
          if (text.isEmpty) return defaultValue;
          return matchInputKeyword(text, options) ??
              (options.contains(text) ? text : null);
        },
      ),
    );
    return value is String ? value : defaultValue;
  }

  /// Waits for objects. Empty Enter accepts the live selection.
  Future<List<int>?> selection({
    required String prompt,
    bool single = false,
    bool clearFirst = false,
    SelectionFilter? filter,
  }) async {
    if (clearFirst) tools.selection.clear();
    final step = SelectionStep(
      session: session,
      tools: tools,
      mode: single ? SelectionMode.single : SelectionMode.multiple,
      initial: clearFirst ? SelectionInitial.clear : SelectionInitial.keep,
      filter: filter,
      onChanged: onSelectionChanged,
    );
    activeSelectionStep = step;
    onSelectionStep?.call(step);
    step.start();
    final typed = _session.request(
      PendingEntry(
        message: prompt,
        kind: CommandPromptKind.selection,
        allowEmpty: true,
        completer: Completer<Object?>(),
        rejectMessage: (raw) => raw.trim().isEmpty ? '' : null,
        accept: (raw) {
          if (raw.trim().isEmpty) {
            return step.canAccept ? step.acceptedIds : null;
          }
          return parseTypedIds(raw);
        },
      ),
    );

    try {
      final resolved = await _session.race<List<int>>(
        fromPointer: () => step.result,
        fromKeyboard: typed,
        convert: (value) => value is List<int> ? value : null,
        onAbandonPointer: step.end,
      );
      if (resolved == null || resolved.isEmpty) return null;
      if (tools.selection.ids.length != resolved.length ||
          !tools.selection.ids.containsAll(resolved)) {
        tools.selection.replace(resolved);
      }
      return resolved;
    } finally {
      step.end();
      if (identical(activeSelectionStep, step)) {
        activeSelectionStep = null;
        onSelectionStep?.call(null);
      }
      onSelectionChanged?.call(null);
    }
  }

  /// Waits for a yes or no. Empty input accepts [defaultValue].
  Future<bool?> confirm({required String prompt, bool? defaultValue}) async {
    final value = await _session.request(
      PendingEntry(
        message: defaultValue == null
            ? prompt
            : '$prompt <${defaultValue ? 'Yes' : 'No'}>',
        kind: CommandPromptKind.choice,
        allowEmpty: defaultValue != null,
        keywords: const ['Yes', 'No'],
        completer: Completer<Object?>(),
        accept: (raw) {
          final text = raw.trim().toLowerCase();
          if (text.isEmpty) return defaultValue;
          if (text == 'y' || text == 'yes') return true;
          if (text == 'n' || text == 'no') return false;
          return null;
        },
      ),
    );
    return value is bool ? value : defaultValue;
  }

  /// Waits for a point or one of [keywords] at the same prompt.
  ///
  /// Empty Enter finishes (returns null), which is what a vertex loop needs.
  Future<PointOrKeyword?> pointOrKeyword({
    required String prompt,
    Vec2? anchor,
    List<String> keywords = const [],
    bool finishable = true,
    PreviewBuilder? preview,
    List<Vec2> markers = const [],
  }) async {
    final base = anchor ?? _lastPoint;
    final label = keywords.isEmpty ? prompt : '$prompt [${keywords.join('/')}]';
    final tool = PointPromptTool(
      message: label,
      anchor: base,
      preview: preview,
      markers: markers,
    );
    reportMarkers?.call(markers);
    final typed = _session.request(
      PendingEntry(
        message: label,
        allowFinish: finishable,
        keywords: keywords,
        finishKeywords: const [],
        completer: Completer<Object?>(),
        accept: (raw) {
          final matched = matchInputKeyword(raw, keywords);
          if (matched != null) return PointOrKeyword.keyword(matched);
          final point = CoordinateParser.parse(raw, base: base);
          return point == null ? null : PointOrKeyword.point(point);
        },
      ),
    );
    final resolved = await _session.race<PointOrKeyword>(
      fromPointer: () {
        tools.push(tool);
        return tool.result.then(PointOrKeyword.point);
      },
      fromKeyboard: typed,
      convert: (value) {
        if (value is PointOrKeyword) return value;
        if (value is Vec2) return PointOrKeyword.point(value);
        if (value is String) {
          final matched = matchInputKeyword(value, keywords);
          return matched == null ? null : PointOrKeyword.keyword(matched);
        }
        return null;
      },
      onAbandonPointer: () => _abandon(tool),
    );
    if (resolved != null && resolved.isPoint) {
      _lastPoint = resolved.point!;
      onPick?.call(resolved.point!);
    }
    return resolved;
  }

  /// Tears down the prompt the way Escape does.
  void cancel() {
    _session.cancel();
    final step = activeSelectionStep;
    if (step != null) {
      step.end();
      return;
    }
    if (identical(tools.activeTool, tools.defaultTool)) return;
    tools.cancel();
  }

  /// Releases a prompt after a command completed normally.
  void finish() {
    _session.cancel();
    tools.finishTool();
  }

  /// Drops a pointer prompt only while this prompt still owns it.
  void _abandon(CadTool tool) {
    if (!identical(tools.activeTool, tool)) return;
    tools.cancel();
  }
}

/// Parses the ids a person types into a selection prompt.
List<int>? parseTypedIds(String raw) {
  final ids = <int>[];
  for (final part in raw.split(RegExp(r'[,;\s]+'))) {
    final id = int.tryParse(part.trim());
    if (id != null) ids.add(id);
  }
  return ids.isEmpty ? null : ids;
}
