import 'dart:math' as math;

import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';
import 'package:fancad_widget/fancad_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/l10n.dart';
import '../widgets/dialog_buttons.dart';

/// The pattern, scale, and angle a hatch editor commits.
class HatchEditCommit {
  const HatchEditCommit({
    required this.patternName,
    required this.scale,
    required this.angleDegrees,
  });

  final String patternName;
  final double scale;
  final double angleDegrees;
}

/// The hatch pattern editor, in the same floating window as the text editors.
///
/// Pattern names are the built-in table plus whatever the file already uses;
/// SOLID switches the fill off the pattern table.
class HatchEditOverlay extends StatefulWidget {
  const HatchEditOverlay({
    super.key,
    required this.entity,
    required this.viewport,
    this.anchor,
    required this.onCommit,
    required this.onCancel,
    this.onPreview,
  });

  final HatchEntity entity;
  final CadViewport viewport;

  /// World point under the double-click. The card's top-left sits here.
  final Vec2? anchor;

  final ValueChanged<HatchEditCommit> onCommit;
  final VoidCallback onCancel;

  /// Called with every valid value change so the canvas can show it before
  /// the user saves.
  final ValueChanged<HatchEditCommit>? onPreview;

  @override
  State<HatchEditOverlay> createState() => _HatchEditOverlayState();
}

class _HatchEditOverlayState extends State<HatchEditOverlay> {
  late String _pattern;
  late final TextEditingController _scale;
  late final TextEditingController _angle;
  late final FocusNode _scaleFocus = FocusNode(debugLabel: 'hatch-scale');
  String? _error;

  @override
  void initState() {
    super.initState();
    _pattern = widget.entity.patternName.toUpperCase();
    _scale = TextEditingController(
      text: _numberText(widget.entity.patternScale),
    );
    _angle = TextEditingController(
      text: _numberText(widget.entity.patternAngle * 180 / math.pi),
    );
    // The command line keeps focus after the window opens. Take it so typing
    // goes to the value field, not to the command hub.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scaleFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _scale.dispose();
    _angle.dispose();
    _scaleFocus.dispose();
    super.dispose();
  }

  /// Built-in patterns in table order, plus a file pattern that is not in it.
  List<String> get _patterns {
    final patterns = HatchPattern.builtIn.keys.toList();
    if (_pattern.isNotEmpty && !patterns.contains(_pattern)) {
      patterns.add(_pattern);
    }
    return patterns;
  }

  void _save() {
    final l10n = context.l10n;
    final scale = double.tryParse(_scale.text.trim());
    if (scale == null) {
      setState(() => _error = l10n.enter_a_number);
      return;
    }
    if (scale <= 0) {
      setState(() => _error = l10n.number_greater_than_zero);
      return;
    }
    final angle = double.tryParse(_angle.text.trim());
    if (angle == null) {
      setState(() => _error = l10n.enter_a_number);
      return;
    }
    setState(() => _error = null);
    widget.onCommit(
      HatchEditCommit(patternName: _pattern, scale: scale, angleDegrees: angle),
    );
  }

  /// The current values when they can be drawn, or null while a field is
  /// half-typed or out of range.
  HatchEditCommit? _validCommit() {
    final scale = double.tryParse(_scale.text.trim());
    if (scale == null || scale <= 0) return null;
    final angle = double.tryParse(_angle.text.trim());
    if (angle == null) return null;
    return HatchEditCommit(
      patternName: _pattern,
      scale: scale,
      angleDegrees: angle,
    );
  }

  void _preview() {
    final commit = _validCommit();
    if (commit != null) widget.onPreview?.call(commit);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tokens = context.tokens;
    final box = widget.entity.computeBounds();
    final origin = widget.anchor ?? (box.isEmpty ? Vec2.zero() : box.center);
    return FanCadCanvasWindow(
      title: l10n.edit_object_window(widget.entity.displayId),
      origin: widget.viewport.toScreen(origin),
      bounds: widget.viewport.size,
      initialSize: const Size(380, 280),
      minSize: const Size(320, 240),
      maxSize: const Size(520, 420),
      closeTooltip: l10n.close,
      onClose: widget.onCancel,
      onBarrierTap: _save,
      name: 'hatch-editor',
      footer: _footer(l10n, tokens),
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: (node, event) {
          if (event is KeyDownEvent &&
              event.logicalKey == LogicalKeyboardKey.escape) {
            widget.onCancel();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(FanCadTokens.space4),
          child: _form(l10n),
        ),
      ),
    );
  }

  Widget _form(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsLabeledRow(
          label: l10n.pattern,
          child: SettingsDropdown<String>(
            key: const Key('hatch-pattern'),
            value: _pattern,
            onChanged: (value) {
              setState(() => _pattern = value);
              _preview();
            },
            options: [
              for (final name in _patterns)
                SettingsDropdownOption(
                  key: Key('hatch-pattern-$name'),
                  value: name,
                  label: name,
                ),
            ],
          ),
        ),
        const SizedBox(height: SettingsSection.itemGap),
        SettingsLabeledRow(
          label: l10n.scale,
          child: SettingsTextField(
            key: const Key('hatch-scale'),
            controller: _scale,
            focusNode: _scaleFocus,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
              _preview();
            },
          ),
        ),
        const SizedBox(height: SettingsSection.itemGap),
        SettingsLabeledRow(
          label: l10n.angle,
          child: SettingsTextField(
            key: const Key('hatch-angle'),
            controller: _angle,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
              signed: true,
            ),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
              _preview();
            },
          ),
        ),
      ],
    );
  }

  Widget _footer(AppLocalizations l10n, FanCadTokens tokens) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: FanCadTokens.space4,
        vertical: FanCadTokens.space2,
      ),
      child: Row(
        children: [
          Expanded(
            child: _error == null
                ? const SizedBox.shrink()
                : Text(
                    _error!,
                    style: tokens.labelStyle.copyWith(color: tokens.danger),
                  ),
          ),
          OutlinedButton(
            key: const Key('hatch-edit-cancel'),
            style: fanCadSecondaryActionStyle(tokens),
            onPressed: widget.onCancel,
            child: Text(l10n.cancel, style: tokens.bodyStyle),
          ),
          const SizedBox(width: FanCadTokens.space2),
          FilledButton(
            key: const Key('hatch-edit-save'),
            style: fanCadPrimaryActionStyle(),
            onPressed: _save,
            child: Text(l10n.save),
          ),
        ],
      ),
    );
  }
}

String _numberText(double value) {
  final text = value.toStringAsFixed(4);
  return text.contains('.') ? text.replaceFirst(RegExp(r'\.?0+$'), '') : text;
}
