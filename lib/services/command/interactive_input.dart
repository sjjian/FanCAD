import 'dart:async';
import 'dart:math' as math;

import 'package:fancad_command/host.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';

import '../../models/command_line.dart';
import '../command_line.dart';
import 'input_session.dart';
import 'input_state.dart';
import 'selection_step.dart';

/// A [CommandInput] that prompts a real user.
///
/// The important property is that a prompt is offered to the pointer and to the
/// keyboard *simultaneously*, and whichever answers first wins while the other
/// is torn down. That is what makes `LINE` feel right: the same prompt accepts a
/// click, `10,20`, `@50<30`, or Escape, and the command that issued it does not
/// know or care which happened.
class InteractiveCommandInput extends CommandInput {
  InteractiveCommandInput({
    required this.sessionId,
    required this.tools,
    required this.commandLine,
    required this.args,
    required InputState inputState,
    required List<CommandParam> params,
    this.controller,
  }) : _inputState = inputState,
       _params = params;

  /// Drawing tab this input belongs to. Prompts are stored per tab so another
  /// drawing cannot answer them.
  final String sessionId;

  final ToolController tools;
  final CommandLineNotifier commandLine;

  /// Arguments supplied up front, for example by the command line's own
  /// `line 0,0 10,10` form. A prompt whose value is already known is not shown.
  final CommandArgs args;

  final InputState _inputState;
  final List<CommandParam> _params;

  /// Folder for the live prompt state. Null in headless tests and hosts that
  /// only need the command result.
  final CommandController? controller;

  /// The per-tab prompt and pointer/keyboard race for this command.
  late final InputSession _session = InputSession(
    tabId: sessionId,
    commandLine: commandLine,
    state: _inputState,
    controller: controller,
  );

  /// The object-selection step currently waiting, if any.
  SelectionStep? _selectionStep;

  SelectionStep? get selectionStep => _selectionStep;

  /// Live text, error and Enter visibility for the command hub.
  InputState get inputState => _session.state;

  /// Re-validates the field's text for the current prompt.
  void updateText(String text) => _session.updateText(text);

  /// Mirrors a prefill into the prompt without opening candidates.
  void syncText(String text) => _session.syncText(text);

  bool _cancelled = false;

  /// The last point the user supplied, which relative coordinate entry and
  /// rubber banding are both measured from.
  Vec2? lastPoint;

  @override
  Vec2? get lastPick => lastPoint;

  PreviewBuilder? _preview;
  List<Vec2> _markers = const [];

  @override
  void setPreview(PreviewBuilder? builder) => _preview = builder;

  @override
  void setMarkers(List<Vec2> points) => _markers = points;

  /// Vertices collected so far by the interactive command.
  int get collectedPointCount => _markers.length;

  @override
  bool get isInteractive => true;

  @override
  bool get canHandOff => false;

  @override
  bool get isCancelled => _cancelled;

  void cancel() {
    _cancelled = true;
    _session.cancel();
    // A selection step answers through the live selection. Cancelling keeps
    // it: the objects the user picked are still useful for the next command.
    final step = _selectionStep;
    if (step != null) {
      step.end();
      return;
    }
    // The idle selection tool has no prompt to tear down, and cancelling it
    // would clear the selection.
    if (identical(tools.activeTool, tools.defaultTool)) return;
    tools.cancel();
  }

  /// Releases a command that completed normally.
  ///
  /// Drops any leftover prompt and returns to the default tool without calling
  /// the select tool's cancel, so a selection the command just made survives.
  void finish() {
    _cancelled = true;
    _session.cancel();
    tools.finishTool();
  }

  /// The next declared parameter this prompt can answer, if unused.
  CommandParam? _nextParam(InputSpec<Object?> prompt) {
    for (final param in _params) {
      final name = param.name;
      if (name == null || args.isConsumed(name)) continue;
      if (!prompt.accepts(param)) continue;
      return param;
    }
    return null;
  }

  /// A pre-supplied value for the next accepted parameter, or null.
  ///
  /// The value is decoded with the prompt spec, not the declared one, so a
  /// distance prompt can still be answered by a declared number and a
  /// selection prompt by a declared entity.
  T? _preSupplied<T>(InputSpec<T> prompt) {
    final param = _nextParam(prompt);
    if (param == null) return null;
    final name = param.name!;
    args.consume(name);
    final value = args.value(name, param);
    if (value == null) {
      final fallback = param.defaultValue;
      if (fallback == null) return null;
      final decoded = prompt.unwrap(param.encode(fallback));
      return decoded.canAccept ? decoded.value : null;
    }
    final decoded = prompt.unwrap(value);
    return decoded.canAccept ? decoded.value : null;
  }

  Future<Object?> _request(PendingEntry entry) {
    controller?.beginPrompt(
      CommandPromptView(
        message: entry.message,
        keywords: entry.keywords,
        allowEmpty: entry.allowEmpty,
        allowFinish: entry.allowFinish,
        kind: entry.prompt.kind,
      ),
    );
    return _session.request(entry).whenComplete(() => controller?.endPrompt());
  }

  // -------------------------------------------------------------------------
  // Prompts
  // -------------------------------------------------------------------------

  @override
  Future<T?> ask<T>(InputSpec<T> spec) async {
    if (spec is PointInputSpec) {
      return await _point(spec as PointInputSpec) as T?;
    }
    if (spec is PointOrKeywordInputSpec) {
      return await _pointOrKeyword(spec as PointOrKeywordInputSpec) as T?;
    }
    if (spec is PointRunInputSpec) {
      return await _pointRun(spec as PointRunInputSpec) as T?;
    }
    if (spec is DistanceInputSpec) {
      return await _distance(spec as DistanceInputSpec) as T?;
    }
    if (spec is AngleInputSpec) {
      return await _angle(spec as AngleInputSpec) as T?;
    }
    if (spec is NumberInputSpec) {
      return await _number(spec as NumberInputSpec) as T?;
    }
    if (spec is IntegerInputSpec) {
      return await _integer(spec as IntegerInputSpec) as T?;
    }
    if (spec is TextInputSpec) {
      return await _text(spec as TextInputSpec) as T?;
    }
    if (spec is KeywordInputSpec) {
      return await _keyword(spec as KeywordInputSpec) as T?;
    }
    if (spec is ConfirmInputSpec) {
      return await _confirm(spec as ConfirmInputSpec) as T?;
    }
    if (spec is SelectionInputSpec) {
      return await _selection(spec as SelectionInputSpec) as T?;
    }
    if (spec is EntityInputSpec) {
      return await _entity(spec as EntityInputSpec) as T?;
    }
    if (spec is WindowInputSpec) {
      return await _window(spec as WindowInputSpec) as T?;
    }
    if (spec is JsonInputSpec) {
      // JSON values are supplied by scripts and plugins; there is no prompt
      // that could collect one without inventing an encoding.
      throw UnsupportedError('JSON input is not interactive');
    }
    throw UnsupportedError('Unsupported input spec: ${spec.runtimeType}');
  }

  Future<Vec2?> _point(PointInputSpec spec) async {
    final supplied = _preSupplied(spec);
    if (supplied != null) {
      lastPoint = supplied;
      return supplied;
    }

    final anchor = spec.basePoint ?? lastPoint;
    final tool = PointPromptTool(
      message: spec.effectivePresentation.action,
      anchor: anchor,
      preview: spec.preview ?? _preview,
      markers: spec.markers.isEmpty ? _markers : spec.markers,
    );
    final allowFinish =
        spec.emptyPolicy == InputEmptyPolicy.finish ||
        spec.emptyPolicy == InputEmptyPolicy.acceptNull;
    // A continuous step gets a Finish chip. Empty Enter still finishes too.
    final finish = allowFinish ? commandLine.l10n.finish : null;
    final typed = _request(
      PendingEntry(
        message: spec.effectivePresentation.action,
        allowFinish: allowFinish,
        keywords: finish == null ? const [] : [finish],
        finishKeywords: finish == null ? const [] : [finish],
        completer: Completer<Object?>(),
        accept: (raw) => CoordinateParser.parse(raw, base: anchor),
      ),
    );

    final resolved = await _race<Vec2>(
      fromPointer: () {
        tools.push(tool);
        return tool.result;
      },
      fromKeyboard: typed,
      convert: (value) => value is Vec2 ? value : null,
      onAbandonPointer: () => _abandon(tool),
    );
    if (resolved != null) lastPoint = resolved;
    return resolved;
  }

  Future<PointOrKeyword?> _pointOrKeyword(PointOrKeywordInputSpec spec) async {
    final supplied = _preSupplied(spec);
    if (supplied != null) {
      if (supplied.isPoint) lastPoint = supplied.point;
      return supplied;
    }

    final anchor = spec.basePoint ?? lastPoint;
    final keywords = spec.keywords;
    final label = keywords.isEmpty
        ? spec.effectivePresentation.action
        : '${spec.effectivePresentation.action} [${keywords.join('/')}]';
    final tool = PointPromptTool(
      message: label,
      anchor: anchor,
      preview: spec.preview ?? _preview,
      markers: spec.markers.isEmpty ? _markers : spec.markers,
    );
    final typed = _request(
      PendingEntry(
        message: label,
        allowFinish: true,
        completer: Completer<Object?>(),
        keywords: keywords,
        accept: (raw) {
          final matched = matchInputKeyword(raw, keywords);
          if (matched != null) return PointOrKeyword.keyword(matched);
          final point = CoordinateParser.parse(raw, base: anchor);
          return point == null ? null : PointOrKeyword.point(point);
        },
      ),
    );

    final resolved = await _race<PointOrKeyword>(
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
    if (resolved != null && resolved.isPoint) lastPoint = resolved.point;
    return resolved;
  }

  Future<List<Vec2>> _pointRun(PointRunInputSpec spec) async {
    final points = <Vec2>[];
    final maxPoints = spec.maxPoints;
    while (maxPoints == null || points.length < maxPoints) {
      final next = await _point(
        PointInputSpec(
          prompt: spec.effectivePresentation.action,
          basePoint: points.isEmpty ? spec.basePoint ?? lastPoint : points.last,
          preview: spec.preview,
          markers: [...spec.markers, ...points],
          emptyPolicy: InputEmptyPolicy.finish,
        ),
      );
      if (next == null) break;
      points.add(next);
    }
    if (points.length < spec.minPoints) throw const CommandCancelled();
    return points;
  }

  Future<double> _distance(DistanceInputSpec spec) async {
    final supplied = _preSupplied(spec);
    if (supplied != null) return supplied;

    final anchor = spec.basePoint ?? lastPoint;
    // A distance can be typed as a number or picked as a second point, which is
    // how a draughtsman actually specifies a radius or an offset.
    final tool = PointPromptTool(
      message: spec.effectivePresentation.action,
      anchor: anchor,
      preview: spec.preview ?? _preview,
      markers: spec.markers.isEmpty ? _markers : spec.markers,
    );
    final typed = _request(
      PendingEntry(
        message: spec.effectivePresentation.action,
        kind: CommandPromptKind.measure,
        completer: Completer<Object?>(),
        accept: (raw) {
          final direct = CoordinateParser.parseDistance(raw);
          if (direct != null) return spec.tryValidate(direct);
          final asPoint = CoordinateParser.parse(raw, base: anchor);
          if (asPoint != null && anchor != null) {
            return spec.tryValidate(anchor.distanceTo(asPoint));
          }
          return null;
        },
      ),
    );

    final resolved = await _race<double>(
      fromPointer: () {
        tools.push(tool);
        return tool.result.then((picked) {
          lastPoint = picked;
          return anchor == null ? picked.length : anchor.distanceTo(picked);
        });
      },
      fromKeyboard: typed,
      convert: _asDouble,
      onAbandonPointer: () => _abandon(tool),
    );
    if (resolved == null) throw const CommandCancelled();
    return resolved;
  }

  Future<double> _angle(AngleInputSpec spec) async {
    final supplied = _preSupplied(spec);
    if (supplied != null) return supplied;

    final anchor = spec.basePoint ?? lastPoint;
    final tool = PointPromptTool(
      message: spec.effectivePresentation.action,
      anchor: anchor,
      preview: spec.preview ?? _preview,
      markers: spec.markers.isEmpty ? _markers : spec.markers,
    );
    final typed = _request(
      PendingEntry(
        message: spec.effectivePresentation.action,
        kind: CommandPromptKind.measure,
        completer: Completer<Object?>(),
        accept: (raw) {
          final radians = CoordinateParser.parseAngle(raw);
          return radians == null
              ? null
              : spec.tryValidate(radians * 180 / math.pi);
        },
      ),
    );

    final resolved = await _race<double>(
      fromPointer: () {
        tools.push(tool);
        return tool.result.then((picked) {
          lastPoint = picked;
          final radians = anchor == null
              ? picked.angle
              : (picked - anchor).angle;
          return radians * 180 / math.pi;
        });
      },
      fromKeyboard: typed,
      convert: _asDouble,
      onAbandonPointer: () => _abandon(tool),
    );
    if (resolved == null) throw const CommandCancelled();
    return resolved;
  }

  Future<double> _number(NumberInputSpec spec) async {
    final supplied = _preSupplied(spec);
    if (supplied != null) return supplied;
    final defaultValue = spec.defaultValue;
    final label = defaultValue == null
        ? spec.effectivePresentation.action
        : '${spec.effectivePresentation.action} <${_format(defaultValue)}>';
    final value = await _request(
      PendingEntry(
        message: label,
        kind: CommandPromptKind.number,
        completer: Completer<Object?>(),
        allowEmpty: defaultValue != null,
        accept: (raw) {
          final parsed = raw.isEmpty
              ? defaultValue
              : CoordinateParser.parseDistance(raw);
          return spec.tryValidate(parsed);
        },
      ),
    );
    final resolved = _asDouble(value) ?? defaultValue;
    if (resolved == null) throw const CommandCancelled();
    return resolved;
  }

  Future<int> _integer(IntegerInputSpec spec) async {
    final supplied = _preSupplied(spec);
    if (supplied != null) return supplied;
    final defaultValue = spec.defaultValue;
    final label = defaultValue == null
        ? spec.effectivePresentation.action
        : '${spec.effectivePresentation.action} <$defaultValue>';
    final value = await _request(
      PendingEntry(
        message: label,
        kind: CommandPromptKind.number,
        completer: Completer<Object?>(),
        allowEmpty: defaultValue != null,
        accept: (raw) {
          final parsed = raw.isEmpty ? defaultValue : int.tryParse(raw.trim());
          return spec.tryValidate(parsed);
        },
      ),
    );
    final resolved = value is int ? value : _asDouble(value)?.round();
    if (resolved == null) throw const CommandCancelled();
    return resolved;
  }

  Future<String> _text(TextInputSpec spec) async {
    final supplied = _preSupplied(spec);
    if (supplied != null && supplied.isNotEmpty) {
      return supplied;
    }
    final defaultValue = spec.defaultValue;
    final label = defaultValue == null || defaultValue.isEmpty
        ? spec.effectivePresentation.action
        : '${spec.effectivePresentation.action} <$defaultValue>';
    final candidates = spec.candidates;
    final value = await _request(
      PendingEntry(
        message: label,
        kind: CommandPromptKind.text,
        completer: Completer<Object?>(),
        allowEmpty: defaultValue != null,
        candidates: candidates,
        rejectMessage: (raw) {
          // A command's own validator explains its rejection (duplicate name,
          // reserved prefix). The command line supplies candidate and generic
          // fallbacks in the current language when this returns null.
          final matched = candidates?.match(raw);
          final parsed = matched?.value ?? (raw.isEmpty ? defaultValue : raw);
          final validation = spec.validator?.call(parsed ?? '');
          return validation != null && !validation.canAccept
              ? validation.error
              : null;
        },
        accept: (raw) {
          final matched = candidates?.match(raw);
          final parsed = matched?.value ?? (raw.isEmpty ? defaultValue : raw);
          return spec.tryValidate(parsed);
        },
      ),
    );
    if (value is! String) throw const CommandCancelled();
    return value;
  }

  Future<String> _keyword(KeywordInputSpec spec) async {
    final supplied = _preSupplied(spec);
    if (supplied != null) return supplied;
    final defaultOption = spec.defaultOption;
    final label = defaultOption == null
        ? '${spec.effectivePresentation.action} [${spec.options.join('/')}]'
        : '${spec.effectivePresentation.action} [${spec.options.join('/')}] '
              '<$defaultOption>';
    PreviewHoldTool? hold;
    if (_preview != null || _markers.isNotEmpty) {
      hold = PreviewHoldTool(
        message: label,
        preview: _preview,
        markers: _markers,
      );
      tools.push(hold);
    }
    try {
      final value = await _request(
        PendingEntry(
          message: label,
          kind: CommandPromptKind.choice,
          completer: Completer<Object?>(),
          keywords: spec.options,
          allowEmpty: defaultOption != null,
          accept: (raw) {
            final parsed = raw.isEmpty
                ? defaultOption
                : matchInputKeyword(raw, spec.options);
            return spec.tryValidate(parsed);
          },
        ),
      );
      if (value is! String) throw const CommandCancelled();
      return value;
    } finally {
      if (hold != null) tools.finishTool();
    }
  }

  Future<bool> _confirm(ConfirmInputSpec spec) async {
    final supplied = _preSupplied(spec);
    if (supplied != null) return supplied;
    final answer = await _keyword(
      KeywordInputSpec(
        prompt: spec.effectivePresentation.action,
        options: const ['Yes', 'No'],
        defaultOption: (spec.defaultValue ?? false) ? 'Yes' : 'No',
      ),
    );
    return answer == 'Yes';
  }

  Future<int> _entity(EntityInputSpec spec) async {
    final ids = await _selection(
      SelectionInputSpec(
        name: spec.name,
        prompt: spec.effectivePresentation.action,
        mode: SelectionMode.single,
        minCount: 1,
        filter: spec.filter,
      ),
    );
    if (ids.isEmpty) throw const CommandCancelled();
    return ids.first;
  }

  Future<List<int>> _selection(SelectionInputSpec spec) async {
    final param = _nextParam(spec);
    if (param != null) {
      final name = param.name!;
      args.consume(name);
      final value = args.value(name, param);
      final ids = value == null ? null : spec.unwrap(value).value;
      // Explicit ids are caller intent; the filter only narrows interactive
      // picks and a canvas selection, not ids supplied by a script or AI.
      if (ids != null && ids.isNotEmpty) return ids;
    }

    final step = SelectionStep(
      session: tools.session,
      tools: tools,
      mode: spec.mode,
      minCount: spec.minCount,
      initial: spec.initial,
      filter: spec.filter,
      autoAcceptSingleOnChange: spec.autoAcceptSingleOnChange,
      onChanged: controller?.updateSelection,
    );
    _selectionStep = step;
    step.start();

    // An empty Enter accepts the live selection; a typed list of ids is still
    // accepted for scripts and keyboard-oriented users. "All" and "Last" are
    // gone, as is Space-to-accept.
    final typed = _request(
      PendingEntry(
        message: spec.effectivePresentation.action,
        kind: CommandPromptKind.selection,
        allowEmpty: true,
        completer: Completer<Object?>(),
        rejectMessage: (raw) => raw.trim().isEmpty ? '' : null,
        accept: (raw) {
          if (raw.trim().isEmpty) {
            return step.canAccept ? step.acceptedIds : null;
          }
          return CommandArgs({'ids': raw}).ids('ids');
        },
      ),
    );

    try {
      final resolved = await _race<List<int>>(
        fromPointer: () => step.result,
        fromKeyboard: typed,
        convert: (value) => value is List<int> ? value : null,
        onAbandonPointer: step.end,
      );
      if (resolved == null || resolved.isEmpty) {
        throw const CommandCancelled();
      }
      // A pick already changed the live selection; typed ids did not. Replacing
      // only when they differ keeps the canvas and the accepted value in step.
      if (!_sameIds(tools.selection.ids, resolved)) {
        tools.selection.replace(resolved);
      }
      return resolved;
    } finally {
      step.end();
      if (identical(_selectionStep, step)) _selectionStep = null;
      controller?.updateSelection(null);
    }
  }

  static bool _sameIds(Set<int> live, List<int> resolved) {
    if (live.length != resolved.length) return false;
    for (final id in resolved) {
      if (!live.contains(id)) return false;
    }
    return true;
  }

  Future<Bounds2> _window(WindowInputSpec spec) async {
    final tool = WindowPromptTool(message: spec.effectivePresentation.action);
    tools.push(tool);
    return tool.result;
  }

  @override
  void write(String message) => commandLine.write(message);

  @override
  void status(String message) => _session.setStatus(message);

  // -------------------------------------------------------------------------
  // Racing the pointer against the keyboard
  // -------------------------------------------------------------------------

  /// Drops a pointer prompt only while this command still owns it.
  ///
  /// A superseded command's losing race can finish after the replacement has
  /// pushed its own tool. Cancelling by identity stops the old cleanup from
  /// tearing down the new prompt.
  void _abandon(CadTool tool) {
    if (!identical(tools.activeTool, tool)) return;
    tools.cancel();
  }

  Future<T?> _race<T>({
    required Future<T> Function() fromPointer,
    required Future<Object?> fromKeyboard,
    required T? Function(Object? value) convert,
    required void Function() onAbandonPointer,
  }) => _session.race<T>(
    fromPointer: fromPointer,
    fromKeyboard: fromKeyboard,
    convert: convert,
    onAbandonPointer: onAbandonPointer,
    onCancelled: () => _cancelled = true,
  );

  static double? _asDouble(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.trim());
    return null;
  }

  static String _format(double value) =>
      value == value.roundToDouble() && value.abs() < 1e15
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(4);
}

/// Answers from [args] first, then hands the leftover prompt to a person.
///
/// This is how an assistant turn that omitted a point becomes a canvas pick
/// instead of a cancelled tool call.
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

  void cancel() {
    primary.cancel();
    final live = _fallback;
    if (live is InteractiveCommandInput) live.cancel();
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
