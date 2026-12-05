import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';
import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../widgets/tokens.dart';
import '../widgets/widgets.dart';
import 'property_menu.dart';

/// The full ACI and true-colour picker behind the short colour menu.
///
/// Returns the chosen stored colour, or null when the dialog is dismissed.
/// ByLayer and ByBlock stay in the short menu because they are inherited
/// values, not colours a palette can represent.
Future<CadColor?> showCadColorDialog(
  BuildContext context, {
  CadColor? initial,
}) {
  final tokens = context.tokens;
  return showFanCadFormWindow<CadColor>(
    context: context,
    builder: (_) => _CadColorDialog(initial: initial, tokens: tokens),
  );
}

/// The full picker as a flyout beside a property row.
Future<CadColor?> showCadColorFlyout(
  BuildContext anchorContext, {
  CadColor? initial,
}) {
  return showPropertyFlyout<CadColor>(
    anchorContext,
    width: 580,
    items: [
      PopupMenuItem<CadColor>(
        enabled: false,
        height: 420,
        padding: EdgeInsets.zero,
        child: _CadColorDialog(
          initial: initial,
          tokens: anchorContext.tokens,
          inline: true,
        ),
      ),
    ],
  );
}

/// A colour chip with the shell's border, used by menus and the picker.
class CadColorSwatch extends StatelessWidget {
  const CadColorSwatch(
    this.color, {
    super.key,
    this.size = 12,
    this.selected = false,
  });

  final Color color;
  final double size;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        border: Border.all(
          color: selected ? tokens.accent : tokens.border,
          width: selected ? 2 : 1,
        ),
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}

class _InheritedColourChoice extends StatelessWidget {
  const _InheritedColourChoice({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(FanCadTokens.radius),
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: FanCadTokens.space2),
        decoration: BoxDecoration(
          color: selected ? tokens.selection : tokens.surfaceRaised,
          borderRadius: BorderRadius.circular(FanCadTokens.radius),
          border: Border.all(
            color: selected ? tokens.accent : tokens.borderStrong,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: FanCadTokens.iconSmall, color: tokens.textMuted),
            const SizedBox(width: FanCadTokens.space2),
            Expanded(child: Text(label, style: tokens.bodyStyle)),
            if (selected)
              Icon(
                Icons.check,
                size: FanCadTokens.iconSmall,
                color: tokens.accent,
              ),
          ],
        ),
      ),
    );
  }
}

class _CadColorDialog extends StatefulWidget {
  const _CadColorDialog({
    required this.initial,
    required this.tokens,
    this.inline = false,
  });

  final CadColor? initial;
  final FanCadTokens tokens;

  /// Renders as a plain panel for the anchored flyout instead of a dialog.
  final bool inline;

  @override
  State<_CadColorDialog> createState() => _CadColorDialogState();
}

class _CadColorDialogState extends State<_CadColorDialog> {
  late final TextEditingController _hex;
  CadColor? _inherited;
  CadColor? _aci;
  CadColor? _hexColor;
  bool _hexInvalid = false;

  CadColor get _effective =>
      _hexColor ?? _inherited ?? _aci ?? const CadColor.indexed(7);

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    if (initial?.kind == ColorKind.trueColor) {
      _hexColor = initial;
      _hex = TextEditingController(text: _hexText(initial!));
    } else {
      _inherited = initial?.isInherited == true ? initial : null;
      _aci = initial?.kind == ColorKind.indexed
          ? initial
          : _inherited == null
          ? const CadColor.indexed(7)
          : null;
      _hex = TextEditingController();
    }
  }

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _selectAci(int index) {
    _hex.clear();
    setState(() {
      _inherited = null;
      _aci = CadColor.indexed(index);
      _hexColor = null;
      _hexInvalid = false;
    });
  }

  void _selectInherited(CadColor color) {
    _hex.clear();
    setState(() {
      _inherited = color;
      _aci = null;
      _hexColor = null;
      _hexInvalid = false;
    });
  }

  void _onHexChanged(String raw) {
    final text = raw.trim();
    if (text.isEmpty) {
      setState(() {
        _hexColor = null;
        _hexInvalid = false;
      });
      return;
    }
    final parsed = _parseHex(text);
    setState(() {
      _hexColor = parsed == null ? null : CadColor.rgb(parsed);
      _hexInvalid = parsed == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = widget.tokens;
    final l10n = context.l10n;
    final content = _content(tokens, l10n);
    final actions = _actions(tokens, l10n);
    if (!widget.inline) {
      return FanCadFormWindow(
        name: 'colour-picker',
        title: l10n.colour_picker_title,
        initialSize: const Size(620, 600),
        minSize: const Size(480, 420),
        maxSize: const Size(720, 760),
        footer: FanCadFormFooter(
          cancelKey: const Key('colour-picker-cancel'),
          actionKey: const Key('colour-picker-apply'),
          actionLabel: l10n.apply,
          onCancel: () => Navigator.of(context).pop(),
          onAction: _hexInvalid ? null : _apply,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(FanCadTokens.space4),
          child: content,
        ),
      );
    }
    return SizedBox(
      width: 560,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              FanCadTokens.space4,
              FanCadTokens.space3,
              FanCadTokens.space4,
              FanCadTokens.space2,
            ),
            child: Text(
              l10n.colour_picker_title,
              style: tokens.bodyStyle.copyWith(fontSize: 15),
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: FanCadTokens.space4,
              ),
              child: content,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              FanCadTokens.space4,
              FanCadTokens.space3,
              FanCadTokens.space4,
              FanCadTokens.space3,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                for (var index = 0; index < actions.length; index++) ...[
                  if (index > 0) const SizedBox(width: FanCadTokens.space2),
                  actions[index],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _content(FanCadTokens tokens, AppLocalizations l10n) {
    final palette = tokens.isDark ? AciPalette.dark : AciPalette.light;
    final selectedAci =
        _hexColor == null &&
            _inherited == null &&
            _aci?.kind == ColorKind.indexed
        ? _aci!.value
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: _InheritedColourChoice(
                key: const Key('colour-picker-by-layer'),
                label: l10n.by_layer,
                icon: Icons.layers_outlined,
                selected:
                    _hexColor == null && _inherited?.kind == ColorKind.byLayer,
                onTap: () => _selectInherited(const CadColor.byLayer()),
              ),
            ),
            const SizedBox(width: FanCadTokens.space2),
            Expanded(
              child: _InheritedColourChoice(
                key: const Key('colour-picker-by-block'),
                label: l10n.by_block,
                icon: Icons.inventory_2_outlined,
                selected:
                    _hexColor == null && _inherited?.kind == ColorKind.byBlock,
                onTap: () => _selectInherited(const CadColor.byBlock()),
              ),
            ),
          ],
        ),
        const SizedBox(height: FanCadTokens.space3),
        Text(l10n.colour_picker_aci, style: tokens.sectionTitleStyle),
        const SizedBox(height: FanCadTokens.space2),
        Text(
          selectedAci == null ? _colourCaption(_effective) : 'ACI $selectedAci',
          style: tokens.monoStyle,
        ),
        const SizedBox(height: FanCadTokens.space2),
        Wrap(
          spacing: 2,
          runSpacing: 2,
          children: [
            for (var index = 1; index <= 255; index++)
              Semantics(
                button: true,
                label: 'ACI $index',
                child: Tooltip(
                  message: 'ACI $index',
                  waitDuration: const Duration(milliseconds: 500),
                  child: InkWell(
                    key: Key('colour-picker-swatch-$index'),
                    onTap: () => _selectAci(index),
                    borderRadius: BorderRadius.circular(2),
                    child: CadColorSwatch(
                      palette.indexed(index),
                      size: 16,
                      selected: selectedAci == index,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: FanCadTokens.space4),
        const FanCadHairline(strong: false),
        const SizedBox(height: FanCadTokens.space3),
        SettingsLabeledRow(
          label: l10n.colour_picker_true_colour,
          child: Row(
            children: [
              Expanded(
                child: SettingsTextField(
                  key: const Key('colour-picker-hex'),
                  controller: _hex,
                  hintText: l10n.colour_picker_hex_hint,
                  onChanged: _onHexChanged,
                  onSubmitted: (_) {
                    if (!_hexInvalid) _apply();
                  },
                ),
              ),
              const SizedBox(width: FanCadTokens.space2),
              CadColorSwatch(
                _hexInvalid ? tokens.textFaint : palette.colorOf(_effective),
                size: 24,
              ),
            ],
          ),
        ),
        if (_hexInvalid) ...[
          const SizedBox(height: FanCadTokens.space1),
          Text(
            l10n.colour_picker_invalid_hex,
            style: tokens.labelStyle.copyWith(color: tokens.danger),
          ),
        ],
      ],
    );
  }

  List<Widget> _actions(FanCadTokens tokens, AppLocalizations l10n) => [
    TextButton(
      key: const Key('colour-picker-cancel'),
      onPressed: () => Navigator.of(context).pop(),
      child: Text(l10n.cancel, style: tokens.bodyStyle),
    ),
    FilledButton(
      key: const Key('colour-picker-apply'),
      onPressed: _hexInvalid ? null : _apply,
      child: Text(l10n.apply),
    ),
  ];

  void _apply() {
    if (_hexInvalid) return;
    Navigator.of(context).pop(_effective);
  }

  static String _hexText(CadColor color) =>
      '#${color.value.toRadixString(16).padLeft(6, '0')}';

  static int? _parseHex(String raw) {
    final text = raw.startsWith('#') ? raw.substring(1) : raw;
    if (text.length != 6 || !RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(text)) {
      return null;
    }
    return int.tryParse(text, radix: 16);
  }

  static String _colourCaption(CadColor color) => switch (color.kind) {
    ColorKind.byLayer => 'ByLayer',
    ColorKind.byBlock => 'ByBlock',
    ColorKind.indexed => 'ACI ${color.value}',
    ColorKind.trueColor => _hexText(color),
  };
}
