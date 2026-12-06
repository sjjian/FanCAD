import 'dart:math' as math;

import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../models/command_interaction.dart';
import 'canvas_pickers.dart';
import 'selection_step.dart';

/// The bottom panel every non-canvas prompt shares.
///
/// The prompt, field and actions belong to one widget; nothing here reads or
/// writes a global command prompt.
class CanvasPromptPanel extends StatelessWidget {
  const CanvasPromptPanel({
    super.key,
    required this.prompt,
    required this.field,
    this.actions = const [],
    this.below = const [],
  });

  final String prompt;
  final Widget field;
  final List<Widget> actions;
  final List<Widget> below;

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
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(prompt, overflow: TextOverflow.ellipsis),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(width: 200, child: field),
                      ...actions,
                    ],
                  ),
                  if (below.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Wrap(spacing: 6, runSpacing: 4, children: below),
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

/// Keeps the field's own focus while a prompt is live.
void _requestFocus(FocusNode focus) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (focus.context != null) focus.requestFocus();
  });
}

/// Free text, with optional candidates and a validator.
class CanvasTextPrompt extends StatefulWidget {
  const CanvasTextPrompt({
    super.key,
    required this.prompt,
    required this.onDone,
    this.defaultValue,
    this.candidates,
    this.validator,
    this.hintText,
  });

  final String prompt;

  /// Null means the person cancelled or left an optional value unsupplied.
  final ValueChanged<String?> onDone;
  final String? defaultValue;
  final InputCandidates? candidates;
  final InputValidator<String>? validator;
  final String? hintText;

  @override
  State<CanvasTextPrompt> createState() => _CanvasTextPromptState();
}

class _CanvasTextPromptState extends State<CanvasTextPrompt> {
  final TextEditingController _text = TextEditingController();
  final FocusNode _focus = FocusNode(debugLabel: 'text-prompt');
  String? _error;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _focus.onKeyEvent = _onKey;
    final initial = widget.candidates?.initialValue ?? widget.defaultValue;
    if (initial != null) _text.text = initial;
    _requestFocus(_focus);
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      _finish(null);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _submit(String raw) {
    final text = raw.trim();
    if (text.isEmpty) {
      _finish(widget.defaultValue);
      return;
    }
    final validator = widget.validator;
    if (validator != null) {
      final result = validator(text);
      if (!result.canAccept) {
        setState(() => _error = result.error ?? 'Invalid value.');
        return;
      }
      _finish(result.value);
      return;
    }
    final candidates = widget.candidates;
    if (candidates != null) {
      final match = candidates.match(text);
      if (match != null) {
        _finish(match.value);
        return;
      }
      if (!candidates.allowFreeText) {
        setState(() => _error = 'Choose one of the listed values.');
        return;
      }
    }
    _finish(text);
  }

  void _finish(String? value) {
    if (_done) return;
    _done = true;
    widget.onDone(value);
  }

  @override
  Widget build(BuildContext context) {
    final candidates = widget.candidates;
    final rows = candidates == null
        ? const <InputCandidate>[]
        : candidates.filtered(_text.text).take(6).toList();
    return CanvasPromptPanel(
      prompt: widget.prompt,
      field: TextField(
        key: const Key('canvas-text-field'),
        controller: _text,
        focusNode: _focus,
        autofocus: true,
        decoration: InputDecoration(
          isDense: true,
          hintText: widget.hintText ?? candidates?.emptyLabel,
          errorText: _error,
        ),
        onChanged: (_) => setState(() => _error = null),
        onSubmitted: _submit,
        onEditingComplete: () {},
      ),
      actions: [
        if (widget.defaultValue != null)
          TextButton(
            key: const Key('canvas-text-default'),
            onPressed: () => _finish(widget.defaultValue),
            child: Text(widget.defaultValue!),
          ),
      ],
      below: [
        for (final row in rows)
          ActionChip(
            label: Text(
              row.detail == null ? row.label : '${row.label} · ${row.detail}',
            ),
            onPressed: () => _finish(row.value),
          ),
      ],
    );
  }
}

/// A number typed into its own field.
class CanvasNumberPrompt extends StatefulWidget {
  const CanvasNumberPrompt({
    super.key,
    required this.prompt,
    required this.onDone,
    this.defaultValue,
    this.hintText,
  });

  final String prompt;
  final ValueChanged<double?> onDone;
  final double? defaultValue;
  final String? hintText;

  @override
  State<CanvasNumberPrompt> createState() => _CanvasNumberPromptState();
}

class _CanvasNumberPromptState extends State<CanvasNumberPrompt> {
  final TextEditingController _text = TextEditingController();
  final FocusNode _focus = FocusNode(debugLabel: 'number-prompt');
  String? _error;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _focus.onKeyEvent = _onKey;
    _requestFocus(_focus);
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      _finish(null);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _submit(String raw) {
    final text = raw.trim();
    if (text.isEmpty) {
      _finish(widget.defaultValue);
      return;
    }
    final value = CoordinateParser.parseDistance(text) ?? double.tryParse(text);
    if (value == null) {
      setState(() => _error = 'Enter a number.');
      return;
    }
    _finish(value);
  }

  void _finish(double? value) {
    if (_done) return;
    _done = true;
    widget.onDone(value);
  }

  @override
  Widget build(BuildContext context) => CanvasPromptPanel(
    prompt: widget.prompt,
    field: TextField(
      key: const Key('canvas-number-field'),
      controller: _text,
      focusNode: _focus,
      autofocus: true,
      decoration: InputDecoration(
        isDense: true,
        hintText: widget.hintText ?? 'number',
        errorText: _error,
      ),
      onChanged: (_) => setState(() => _error = null),
      onSubmitted: _submit,
      onEditingComplete: () {},
    ),
    actions: [
      if (widget.defaultValue != null)
        TextButton(
          key: const Key('canvas-number-default'),
          onPressed: () => _finish(widget.defaultValue),
          child: Text('${widget.defaultValue}'),
        ),
    ],
  );
}

/// A whole number typed into its own field.
class CanvasIntegerPrompt extends StatefulWidget {
  const CanvasIntegerPrompt({
    super.key,
    required this.prompt,
    required this.onDone,
    this.defaultValue,
    this.hintText,
  });

  final String prompt;
  final ValueChanged<int?> onDone;
  final int? defaultValue;
  final String? hintText;

  @override
  State<CanvasIntegerPrompt> createState() => _CanvasIntegerPromptState();
}

class _CanvasIntegerPromptState extends State<CanvasIntegerPrompt> {
  final TextEditingController _text = TextEditingController();
  final FocusNode _focus = FocusNode(debugLabel: 'integer-prompt');
  String? _error;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _focus.onKeyEvent = _onKey;
    _requestFocus(_focus);
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      _finish(null);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _submit(String raw) {
    final text = raw.trim();
    if (text.isEmpty) {
      _finish(widget.defaultValue);
      return;
    }
    final value = int.tryParse(text);
    if (value == null) {
      setState(() => _error = 'Enter a whole number.');
      return;
    }
    _finish(value);
  }

  void _finish(int? value) {
    if (_done) return;
    _done = true;
    widget.onDone(value);
  }

  @override
  Widget build(BuildContext context) => CanvasPromptPanel(
    prompt: widget.prompt,
    field: TextField(
      key: const Key('canvas-integer-field'),
      controller: _text,
      focusNode: _focus,
      autofocus: true,
      decoration: InputDecoration(
        isDense: true,
        hintText: widget.hintText ?? 'whole number',
        errorText: _error,
      ),
      onChanged: (_) => setState(() => _error = null),
      onSubmitted: _submit,
      onEditingComplete: () {},
    ),
    actions: [
      if (widget.defaultValue != null)
        TextButton(
          key: const Key('canvas-integer-default'),
          onPressed: () => _finish(widget.defaultValue),
          child: Text('${widget.defaultValue}'),
        ),
    ],
  );
}

/// One of a fixed set of keywords, offered as buttons and typed input.
class CanvasKeywordPrompt extends StatefulWidget {
  const CanvasKeywordPrompt({
    super.key,
    required this.prompt,
    required this.options,
    required this.onDone,
    this.defaultValue,
  });

  final String prompt;
  final List<String> options;
  final ValueChanged<String?> onDone;
  final String? defaultValue;

  @override
  State<CanvasKeywordPrompt> createState() => _CanvasKeywordPromptState();
}

class _CanvasKeywordPromptState extends State<CanvasKeywordPrompt> {
  final TextEditingController _text = TextEditingController();
  final FocusNode _focus = FocusNode(debugLabel: 'keyword-prompt');
  String? _error;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _focus.onKeyEvent = _onKey;
    _requestFocus(_focus);
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      _finish(null);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _submit(String raw) {
    final text = raw.trim();
    if (text.isEmpty) {
      _finish(widget.defaultValue);
      return;
    }
    final matched = matchInputKeyword(text, widget.options);
    if (matched == null) {
      setState(() => _error = 'Choose ${widget.options.join(' / ')}.');
      return;
    }
    _finish(matched);
  }

  void _finish(String? value) {
    if (_done) return;
    _done = true;
    widget.onDone(value);
  }

  @override
  Widget build(BuildContext context) => CanvasPromptPanel(
    prompt: widget.prompt,
    field: TextField(
      key: const Key('canvas-keyword-field'),
      controller: _text,
      focusNode: _focus,
      autofocus: true,
      decoration: InputDecoration(
        isDense: true,
        hintText: widget.options.join(' / '),
        errorText: _error,
      ),
      onChanged: (_) => setState(() => _error = null),
      onSubmitted: _submit,
      onEditingComplete: () {},
    ),
    actions: [
      for (final option in widget.options)
        TextButton(
          key: Key('canvas-keyword-$option'),
          onPressed: () => _finish(option),
          child: Text(option),
        ),
    ],
  );
}

/// A yes or no question.
class CanvasConfirmPrompt extends StatefulWidget {
  const CanvasConfirmPrompt({
    super.key,
    required this.prompt,
    required this.onDone,
    this.defaultValue,
  });

  final String prompt;
  final ValueChanged<bool?> onDone;
  final bool? defaultValue;

  @override
  State<CanvasConfirmPrompt> createState() => _CanvasConfirmPromptState();
}

class _CanvasConfirmPromptState extends State<CanvasConfirmPrompt> {
  final TextEditingController _text = TextEditingController();
  final FocusNode _focus = FocusNode(debugLabel: 'confirm-prompt');
  String? _error;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _focus.onKeyEvent = _onKey;
    _requestFocus(_focus);
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      _finish(null);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _submit(String raw) {
    final text = raw.trim().toLowerCase();
    if (text.isEmpty) {
      _finish(widget.defaultValue);
      return;
    }
    if (text == 'y' || text == 'yes') {
      _finish(true);
      return;
    }
    if (text == 'n' || text == 'no') {
      _finish(false);
      return;
    }
    setState(() => _error = 'Answer Yes or No.');
  }

  void _finish(bool? value) {
    if (_done) return;
    _done = true;
    widget.onDone(value);
  }

  @override
  Widget build(BuildContext context) => CanvasPromptPanel(
    prompt: widget.prompt,
    field: TextField(
      key: const Key('canvas-confirm-field'),
      controller: _text,
      focusNode: _focus,
      autofocus: true,
      decoration: InputDecoration(
        isDense: true,
        hintText: 'Yes / No',
        errorText: _error,
      ),
      onChanged: (_) => setState(() => _error = null),
      onSubmitted: _submit,
      onEditingComplete: () {},
    ),
    actions: [
      TextButton(
        key: const Key('canvas-confirm-yes'),
        onPressed: () => _finish(true),
        child: const Text('Yes'),
      ),
      TextButton(
        key: const Key('canvas-confirm-no'),
        onPressed: () => _finish(false),
        child: const Text('No'),
      ),
    ],
  );
}

/// An angle typed in degrees or picked relative to [anchor].
class CanvasAnglePicker extends StatefulWidget {
  const CanvasAnglePicker({
    super.key,
    required this.tools,
    required this.prompt,
    required this.onDone,
    this.anchor,
    this.markers = const [],
    this.preview,
  });

  final ToolController tools;
  final String prompt;
  final ValueChanged<double?> onDone;
  final Vec2? anchor;
  final List<Vec2> markers;
  final PreviewBuilder? preview;

  @override
  State<CanvasAnglePicker> createState() => _CanvasAnglePickerState();
}

class _CanvasAnglePickerState extends State<CanvasAnglePicker> {
  final TextEditingController _text = TextEditingController();
  final FocusNode _focus = FocusNode(debugLabel: 'angle-picker');
  PointPromptTool? _tool;
  String? _error;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _focus.onKeyEvent = _onKey;
    final tool = PointPromptTool(
      message: widget.prompt,
      anchor: widget.anchor,
      markers: widget.markers,
      preview: widget.preview,
    );
    _tool = tool;
    tool.result.then(
      (point) {
        if (!mounted) return;
        _finish(_degreesTo(point));
      },
      onError: (Object _) {
        if (mounted) _finish(null);
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.tools.push(tool);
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
    final tool = _tool;
    _tool = null;
    if (tool != null &&
        identical(widget.tools.activeTool, tool) &&
        !tool.isComplete) {
      widget.tools.cancel();
    }
  }

  double? _degreesTo(Vec2 point) {
    final anchor = widget.anchor;
    if (anchor == null) return null;
    final delta = point - anchor;
    return math.atan2(delta.y, delta.x) * 180 / math.pi;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      _finish(null);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _submit(String raw) {
    final text = raw.trim();
    if (text.isEmpty) {
      _finish(null);
      return;
    }
    final radians = CoordinateParser.parseAngle(text);
    if (radians == null) {
      setState(() => _error = 'Enter an angle.');
      return;
    }
    _finish(radians * 180 / math.pi);
  }

  void _finish(double? value) {
    if (_done) return;
    _done = true;
    _cancelTool();
    widget.onDone(value);
  }

  @override
  Widget build(BuildContext context) => CanvasPromptPanel(
    prompt: widget.prompt,
    field: TextField(
      key: const Key('canvas-angle-field'),
      controller: _text,
      focusNode: _focus,
      autofocus: true,
      decoration: InputDecoration(
        isDense: true,
        hintText: 'degrees',
        errorText: _error,
      ),
      onChanged: (_) => setState(() => _error = null),
      onSubmitted: _submit,
      onEditingComplete: () {},
    ),
  );
}

/// Selects objects on the canvas, with its own step and no prompt bus.
class CanvasSelectionPicker extends StatefulWidget {
  const CanvasSelectionPicker({
    super.key,
    required this.host,
    required this.prompt,
    required this.onDone,
    this.single = false,
    this.clearFirst = false,
    this.filter,
    this.minCount = 1,
    this.autoAcceptSingleOnChange = true,
  });

  final CanvasInteractionHost host;
  final String prompt;

  /// Null means nothing acceptable was selected, or the person cancelled.
  final ValueChanged<List<int>?> onDone;
  final bool single;
  final bool clearFirst;
  final SelectionFilter? filter;
  final int minCount;
  final bool autoAcceptSingleOnChange;

  @override
  State<CanvasSelectionPicker> createState() => _CanvasSelectionPickerState();
}

class _CanvasSelectionPickerState extends State<CanvasSelectionPicker> {
  final TextEditingController _text = TextEditingController();
  final FocusNode _focus = FocusNode(debugLabel: 'selection-picker');
  SelectionStep? _step;
  String? _error;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _focus.onKeyEvent = _onKey;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _start();
      _focus.requestFocus();
    });
  }

  void _start() {
    final session = widget.host.session;
    if (session == null) {
      _finish(null);
      return;
    }
    final step = SelectionStep(
      session: session,
      tools: widget.host.tools,
      mode: widget.single ? SelectionMode.single : SelectionMode.multiple,
      initial: widget.clearFirst
          ? SelectionInitial.clear
          : SelectionInitial.keep,
      filter: widget.filter,
      minCount: widget.minCount,
      autoAcceptSingleOnChange: widget.autoAcceptSingleOnChange,
      onChanged: (view) {
        widget.host.onSelectionChanged?.call(view);
        if (mounted) setState(() => _error = null);
      },
    );
    _step = step;
    widget.host.onSelectionStep?.call(step);
    step.start();
    step.result.then((ids) {
      if (!mounted || _done) return;
      _finish(ids.isEmpty ? null : ids);
    });
  }

  @override
  void dispose() {
    final step = _step;
    _step = null;
    step?.end();
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      _finish(null);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _submit(String raw) {
    final typed = _parseIds(raw);
    if (typed != null) {
      _finish(typed);
      return;
    }
    final step = _step;
    if (step != null && step.canAccept) {
      _finish(step.acceptedIds);
      return;
    }
    setState(() => _error = 'Select at least ${widget.minCount} object(s).');
  }

  void _finish(List<int>? ids) {
    if (_done) return;
    _done = true;
    final step = _step;
    _step = null;
    step?.end();
    final session = widget.host.session;
    if (session != null && ids != null && ids.isNotEmpty) {
      final selection = session.selection;
      if (selection.ids.length != ids.length ||
          !selection.ids.containsAll(ids)) {
        selection.replace(ids);
      }
    }
    widget.host.onSelectionChanged?.call(null);
    widget.host.onSelectionStep?.call(null);
    widget.onDone(ids == null || ids.isEmpty ? null : ids);
  }

  @override
  Widget build(BuildContext context) {
    final step = _step;
    final count = step?.count ?? 0;
    return CanvasPromptPanel(
      prompt: widget.prompt,
      field: TextField(
        key: const Key('canvas-selection-field'),
        controller: _text,
        focusNode: _focus,
        autofocus: true,
        decoration: InputDecoration(
          isDense: true,
          hintText: 'ids, or Enter',
          errorText: _error,
        ),
        onChanged: (_) => setState(() => _error = null),
        onSubmitted: _submit,
        onEditingComplete: () {},
      ),
      actions: [
        Text(
          count >= widget.minCount ? '$count selected' : 'select objects',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        TextButton(
          key: const Key('canvas-selection-accept'),
          onPressed: step != null && step.canAccept
              ? () => _finish(step.acceptedIds)
              : null,
          child: const Text('Enter'),
        ),
        TextButton(
          key: const Key('canvas-selection-cancel'),
          onPressed: () => _finish(null),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

/// Picks one object from the drawing.
class CanvasEntityPicker extends StatelessWidget {
  const CanvasEntityPicker({
    super.key,
    required this.host,
    required this.prompt,
    required this.onDone,
    this.filter,
  });

  final CanvasInteractionHost host;
  final String prompt;
  final ValueChanged<int?> onDone;
  final SelectionFilter? filter;

  @override
  Widget build(BuildContext context) => CanvasSelectionPicker(
    host: host,
    prompt: prompt,
    filter: filter,
    onDone: (ids) => onDone(ids?.firstOrNull),
  );
}

/// Two corners, collected one point at a time.
class CanvasWindowPicker extends StatefulWidget {
  const CanvasWindowPicker({
    super.key,
    required this.tools,
    required this.firstPrompt,
    required this.secondPrompt,
    required this.onDone,
    this.first,
    this.preview,
  });

  final ToolController tools;
  final String firstPrompt;
  final String secondPrompt;
  final ValueChanged<Bounds2?> onDone;
  final Vec2? first;
  final PreviewBuilder? preview;

  @override
  State<CanvasWindowPicker> createState() => _CanvasWindowPickerState();
}

class _CanvasWindowPickerState extends State<CanvasWindowPicker> {
  Vec2? _first;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _first = widget.first;
  }

  void _finish(Bounds2? bounds) {
    if (_done) return;
    _done = true;
    widget.onDone(bounds);
  }

  @override
  Widget build(BuildContext context) {
    final first = _first;
    if (first == null) {
      return CanvasPointPicker(
        key: const ValueKey('canvas-window-first'),
        tools: widget.tools,
        prompt: widget.firstPrompt,
        onDone: (point) {
          if (point == null) {
            _finish(null);
            return;
          }
          setState(() => _first = point);
        },
      );
    }
    return CanvasPointPicker(
      key: ValueKey('canvas-window-second-$first'),
      tools: widget.tools,
      prompt: widget.secondPrompt,
      anchor: first,
      preview: widget.preview,
      onDone: (point) {
        _finish(point == null ? null : Bounds2.fromCorners(first, point));
      },
    );
  }
}

List<int>? _parseIds(String raw) {
  final ids = <int>[];
  for (final part in raw.split(RegExp(r'[,;\s]+'))) {
    final id = int.tryParse(part.trim());
    if (id != null) ids.add(id);
  }
  return ids.isEmpty ? null : ids;
}
