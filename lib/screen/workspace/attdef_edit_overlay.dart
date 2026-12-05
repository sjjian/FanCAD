import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../commands/edit/helpers.dart';
import '../../l10n/l10n.dart';
import '../widgets/tokens.dart';
import '../widgets/widgets.dart';
import 'text_edit_overlay.dart';

/// What the attribute definition editor sends on apply.
///
/// Text fields are null when the user did not touch that part of the text
/// editor, so a style change cannot silently reset a fixed height.
class AttdefEditCommit {
  const AttdefEditCommit({
    required this.tag,
    required this.prompt,
    required this.defaultValue,
    this.height,
    this.rotationDegrees,
    this.styleName,
    this.justify,
    this.widthFactor,
    this.obliqueDegrees,
    this.color,
    required this.invisible,
    required this.constant,
    required this.verify,
    required this.preset,
  });

  final String tag;
  final String prompt;
  final String defaultValue;
  final double? height;
  final double? rotationDegrees;
  final String? styleName;
  final String? justify;
  final double? widthFactor;
  final double? obliqueDegrees;
  final CadColor? color;
  final bool invisible;
  final bool constant;
  final bool verify;
  final bool preset;
}

/// The definition-level editor opened by double-clicking an ATTDEF.
///
/// The left column owns the attribute definition (tag, prompt, mode, scope).
/// The right column is the same text editor used by TEXT, so the default value
/// keeps its formatting toolbar and large content area.
class AttdefEditOverlay extends StatefulWidget {
  const AttdefEditOverlay({
    super.key,
    required this.entity,
    required this.viewport,
    required this.styleNames,
    this.otherTags = const [],
    this.anchor,
    required this.onCommit,
    required this.onCancel,
  });

  final AttdefEntity entity;
  final CadViewport viewport;
  final List<String> styleNames;

  /// Tags already used by other definitions in the same block.
  final List<String> otherTags;

  /// World point under the double-click. The card's top-left sits here.
  final Vec2? anchor;

  /// Returns an error message to keep the editor open, or null on success.
  final Future<String?> Function(AttdefEditCommit commit) onCommit;
  final VoidCallback onCancel;

  @override
  State<AttdefEditOverlay> createState() => _AttdefEditOverlayState();
}

class _AttdefEditOverlayState extends State<AttdefEditOverlay> {
  final GlobalKey<TextEditSurfaceState> _textKey = GlobalKey();
  final FocusNode _tagFocus = FocusNode(debugLabel: 'attdef-edit-tag');
  late final TextEditingController _tag;
  late final TextEditingController _prompt;
  late bool _invisible;
  late bool _constant;
  late bool _verify;
  late bool _preset;
  String? _error;
  bool _applying = false;

  @override
  void initState() {
    super.initState();
    final entity = widget.entity;
    _tag = TextEditingController(text: entity.tag);
    _tag.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _tag.text.length,
    );
    _prompt = TextEditingController(text: entity.prompt);
    _invisible = entity.invisible;
    _constant = entity.constant;
    _verify = entity.verify;
    _preset = entity.preset;
    _tagFocus.addListener(() {
      if (mounted) setState(() {});
    });
    if (entity.tag.trim().isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _tagFocus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _tag.dispose();
    _prompt.dispose();
    _tagFocus.dispose();
    super.dispose();
  }

  void _setNormal() {
    setState(() {
      _invisible = false;
      _constant = false;
      _verify = false;
      _preset = false;
    });
  }

  void _toggleInvisible() {
    setState(() => _invisible = !_invisible);
  }

  void _toggleConstant() {
    setState(() {
      _constant = !_constant;
      if (_constant) {
        _verify = false;
        _preset = false;
      }
    });
  }

  void _toggleVerify() {
    setState(() {
      _verify = !_verify;
      if (_verify) _constant = false;
    });
  }

  void _togglePreset() {
    setState(() {
      _preset = !_preset;
      if (_preset) _constant = false;
    });
  }

  Future<void> _apply([TextEditCommit? textCommit]) async {
    if (_applying) return;
    final text = textCommit ?? _textKey.currentState?.value;
    if (text == null) return;
    final l10n = context.l10n;
    final tag = _tag.text.trim();
    if (tag.isEmpty) {
      setState(() => _error = l10n.attdef_tag_required);
      _tagFocus.requestFocus();
      return;
    }
    final duplicate = widget.otherTags.any(
      (other) => other.toUpperCase() == tag.toUpperCase(),
    );
    if (duplicate) {
      setState(() => _error = l10n.attdef_tag_duplicate(tag));
      _tagFocus.requestFocus();
      return;
    }

    setState(() {
      _error = null;
      _applying = true;
    });
    final error = await widget.onCommit(
      AttdefEditCommit(
        tag: tag,
        prompt: _prompt.text,
        defaultValue: text.field,
        height: text.height,
        rotationDegrees: text.rotation,
        styleName: text.style,
        justify: text.justify,
        widthFactor: text.widthFactor,
        obliqueDegrees: text.oblique,
        color: text.color,
        invisible: _invisible,
        constant: _constant,
        verify: _verify,
        preset: _preset,
      ),
    );
    if (!mounted) return;
    setState(() {
      _applying = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tokens = context.tokens;
    return FanCadCanvasWindow(
      title: l10n.attdef_edit_title(widget.entity.displayId),
      origin: widget.viewport.toScreen(widget.anchor ?? widget.entity.position),
      bounds: widget.viewport.size,
      initialSize: const Size(820, 560),
      minSize: const Size(680, 380),
      maxSize: const Size(1000, 760),
      closeTooltip: l10n.close,
      onClose: widget.onCancel,
      name: 'attdef-editor',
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
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 240,
              child: Container(
                key: const Key('attdef-definition-panel'),
                decoration: BoxDecoration(
                  color: tokens.surfaceRaised,
                  border: Border(right: BorderSide(color: tokens.border)),
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(FanCadTokens.space3),
                  child: _definitionPanel(context, l10n),
                ),
              ),
            ),
            Expanded(
              child: TextEditSurface(
                key: _textKey,
                entity: widget.entity,
                styleNames: widget.styleNames,
                autofocus: widget.entity.tag.trim().isNotEmpty,
                showSaveAction: false,
                onCommit: _apply,
                onCancel: widget.onCancel,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _definitionPanel(BuildContext context, AppLocalizations l10n) {
    final tokens = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.attribute_tag, style: tokens.labelStyle),
        const SizedBox(height: FanCadTokens.space1),
        SettingsTextField(
          key: const Key('attdef-edit-tag'),
          controller: _tag,
          focusNode: _tagFocus,
          style: tokens.monoStyle,
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
        ),
        const SizedBox(height: FanCadTokens.space3),
        Text(l10n.attribute_prompt, style: tokens.labelStyle),
        const SizedBox(height: FanCadTokens.space1),
        SettingsTextField(
          key: const Key('attdef-edit-prompt'),
          controller: _prompt,
        ),
        const SizedBox(height: FanCadTokens.space4),
        Text(l10n.attdef_mode, style: tokens.labelStyle),
        const SizedBox(height: FanCadTokens.space1),
        Wrap(
          spacing: FanCadTokens.space1,
          runSpacing: FanCadTokens.space1,
          children: [
            _modeChip(
              key: 'attdef-mode-normal',
              label: l10n.attdef_mode_normal,
              selected: !_invisible && !_constant && !_verify && !_preset,
              onPressed: _setNormal,
            ),
            _modeChip(
              key: 'attdef-mode-constant',
              label: l10n.attdef_mode_constant,
              selected: _constant,
              onPressed: _toggleConstant,
            ),
            _modeChip(
              key: 'attdef-mode-invisible',
              label: l10n.attdef_mode_invisible,
              selected: _invisible,
              onPressed: _toggleInvisible,
            ),
            _modeChip(
              key: 'attdef-mode-verify',
              label: l10n.attdef_mode_verify,
              selected: _verify,
              onPressed: _toggleVerify,
            ),
            _modeChip(
              key: 'attdef-mode-preset',
              label: l10n.attdef_mode_preset,
              selected: _preset,
              onPressed: _togglePreset,
            ),
          ],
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
            key: const Key('attdef-edit-cancel'),
            style: fanCadSecondaryActionStyle(tokens),
            onPressed: _applying ? null : widget.onCancel,
            child: Text(l10n.cancel, style: tokens.bodyStyle),
          ),
          const SizedBox(width: FanCadTokens.space2),
          FilledButton(
            key: const Key('attdef-edit-apply'),
            style: fanCadPrimaryActionStyle(),
            onPressed: _applying ? null : _apply,
            child: _applying
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(l10n.apply),
          ),
        ],
      ),
    );
  }

  Widget _modeChip({
    required String key,
    required String label,
    required bool selected,
    required VoidCallback onPressed,
  }) {
    return PromptKeywordChip(
      key: Key(key),
      label: label,
      filled: selected,
      onPressed: onPressed,
    );
  }
}
