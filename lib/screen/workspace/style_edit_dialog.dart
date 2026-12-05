import 'dart:math' as math;

import 'package:fancad_core/fancad_core.dart';
import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../widgets/tokens.dart';
import '../widgets/widgets.dart';
import 'command_dialogs.dart';
import 'property_edit_dialog.dart';

const _newStyle = '\u0000new';

/// Chooses a text style, then edits its fields. Returns command arguments.
Future<Map<String, Object?>?> showTextStyleEditor(
  BuildContext context, {
  required String title,
  required CadDocument document,
}) async {
  final name = await _chooseStyleName(
    context,
    title: title,
    names: [for (final style in document.textStyles.values) style.name],
    current: document.currentTextStyle,
  );
  if (name == null || !context.mounted) return null;
  final existing = document.namedTextStyle(name);
  final style = existing ?? TextStyleDef(name: name);
  final tokens = context.tokens;
  return showDialog<Map<String, Object?>>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.4),
    builder: (context) => _TextStyleDialog(
      title: title,
      style: style,
      makeCurrent: existing == null || document.currentTextStyle == style.name,
      tokens: tokens,
    ),
  );
}

/// Chooses a dimension style, then edits its fields.
Future<Map<String, Object?>?> showDimStyleEditor(
  BuildContext context, {
  required String title,
  required CadDocument document,
}) async {
  final name = await _chooseStyleName(
    context,
    title: title,
    names: [for (final style in document.dimStyles.values) style.name],
    current: document.currentDimStyle,
  );
  if (name == null || !context.mounted) return null;
  final existing = document.namedDimStyle(name);
  final style = existing ?? DimStyleDef(name: name);
  final tokens = context.tokens;
  return showDialog<Map<String, Object?>>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.4),
    builder: (context) => _DimStyleDialog(
      title: title,
      style: style,
      textStyles: [
        for (final textStyle in document.textStyles.values) textStyle.name,
      ]..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase())),
      makeCurrent: existing == null || document.currentDimStyle == style.name,
      tokens: tokens,
    ),
  );
}

Future<String?> _chooseStyleName(
  BuildContext context, {
  required String title,
  required List<String> names,
  required String current,
}) async {
  final sorted = [...names]
    ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  final l10n = context.l10n;
  final choice = await showCommandChoiceDialog<String>(
    context,
    title: title,
    selected: current,
    choices: [
      for (final name in sorted)
        CommandChoice(key: Key('style-choice-$name'), value: name, label: name),
      CommandChoice(
        key: const Key('style-choice-new'),
        value: _newStyle,
        label: l10n.new_style,
      ),
    ],
  );
  if (choice == null || !context.mounted) return null;
  if (choice != _newStyle) return choice;
  final name = await showPropertyNameDialog(
    context,
    title: title,
    initialValue: '',
    hintText: l10n.new_style,
  );
  if (name == null || !context.mounted) return null;
  final trimmed = name.trim();
  return trimmed.isEmpty ? null : trimmed;
}

class _TextStyleDialog extends StatefulWidget {
  const _TextStyleDialog({
    required this.title,
    required this.style,
    required this.makeCurrent,
    required this.tokens,
  });

  final String title;
  final TextStyleDef style;
  final bool makeCurrent;
  final FanCadTokens tokens;

  @override
  State<_TextStyleDialog> createState() => _TextStyleDialogState();
}

class _TextStyleDialogState extends State<_TextStyleDialog> {
  late final _font = TextEditingController(text: widget.style.fontFamily);
  late final _bigFont = TextEditingController(text: widget.style.bigFontFamily);
  late final _height = TextEditingController(
    text: _number(widget.style.height),
  );
  late final _widthFactor = TextEditingController(
    text: _number(widget.style.widthFactor),
  );
  late final _oblique = TextEditingController(
    text: _number(widget.style.obliqueAngle * 180 / math.pi),
  );
  late bool _current = widget.makeCurrent;
  String? _error;

  Iterable<TextEditingController> get _controllers => [
    _font,
    _bigFont,
    _height,
    _widthFactor,
    _oblique,
  ];

  @override
  void initState() {
    super.initState();
    for (final controller in _controllers) {
      controller.addListener(_validate);
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _validate() {
    final height = double.tryParse(_height.text.trim());
    final widthFactor = double.tryParse(_widthFactor.text.trim());
    final oblique = double.tryParse(_oblique.text.trim());
    final error = height == null || widthFactor == null || oblique == null
        ? context.l10n.enter_a_number
        : height < 0
        ? context.l10n.number_zero_or_greater
        : widthFactor <= 0
        ? context.l10n.number_greater_than_zero
        : null;
    if (error == _error) return;
    setState(() => _error = error);
  }

  void _apply() {
    if (_error != null) return;
    Navigator.of(context).pop({
      'name': widget.style.name,
      'font': _font.text.trim(),
      'bigFont': _bigFont.text.trim(),
      'height': double.parse(_height.text.trim()),
      'widthFactor': double.parse(_widthFactor.text.trim()),
      'oblique': double.parse(_oblique.text.trim()),
      'current': _current,
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = widget.tokens;
    final l10n = context.l10n;
    return AlertDialog(
      backgroundColor: tokens.surfaceOverlay,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(FanCadTokens.radiusLarge),
        side: BorderSide(color: tokens.borderStrong),
      ),
      title: Text(widget.title, style: tokens.bodyStyle.copyWith(fontSize: 15)),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SettingsLabeledRow(
                label: l10n.style,
                child: Text(widget.style.name, style: tokens.monoStyle),
              ),
              _gap(),
              SettingsLabeledRow(
                label: l10n.font,
                child: SettingsTextField(
                  key: const Key('text-style-font'),
                  controller: _font,
                ),
              ),
              _gap(),
              SettingsLabeledRow(
                label: l10n.big_font,
                child: SettingsTextField(
                  key: const Key('text-style-big-font'),
                  controller: _bigFont,
                ),
              ),
              _gap(),
              SettingsLabeledRow(
                label: l10n.height,
                child: SettingsTextField(
                  key: const Key('text-style-height'),
                  controller: _height,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                ),
              ),
              _gap(),
              SettingsLabeledRow(
                label: l10n.width_factor,
                child: SettingsTextField(
                  key: const Key('text-style-width-factor'),
                  controller: _widthFactor,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                ),
              ),
              _gap(),
              SettingsLabeledRow(
                label: l10n.oblique,
                child: SettingsTextField(
                  key: const Key('text-style-oblique'),
                  controller: _oblique,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                ),
              ),
              _gap(),
              SettingsToggle(
                key: const Key('text-style-current'),
                label: l10n.make_current,
                value: _current,
                onChanged: (value) => setState(() => _current = value),
              ),
              if (_error != null) ...[
                _gap(),
                Text(
                  _error!,
                  style: tokens.labelStyle.copyWith(color: tokens.danger),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          key: const Key('text-style-cancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel, style: tokens.bodyStyle),
        ),
        FilledButton(
          key: const Key('text-style-apply'),
          onPressed: _error == null ? _apply : null,
          child: Text(l10n.apply),
        ),
      ],
    );
  }

  Widget _gap() => const SizedBox(height: FanCadTokens.space2);

  static String _number(double value) {
    final text = value.toStringAsFixed(4);
    return text.contains('.') ? text.replaceFirst(RegExp(r'\.?0+$'), '') : text;
  }
}

class _DimStyleDialog extends StatefulWidget {
  const _DimStyleDialog({
    required this.title,
    required this.style,
    required this.textStyles,
    required this.makeCurrent,
    required this.tokens,
  });

  final String title;
  final DimStyleDef style;
  final List<String> textStyles;
  final bool makeCurrent;
  final FanCadTokens tokens;

  @override
  State<_DimStyleDialog> createState() => _DimStyleDialogState();
}

class _DimStyleDialogState extends State<_DimStyleDialog> {
  late final _textHeight = TextEditingController(
    text: _number(widget.style.textHeight),
  );
  late final _arrowSize = TextEditingController(
    text: _number(widget.style.arrowSize),
  );
  late final _decimals = TextEditingController(
    text: '${widget.style.decimalPlaces}',
  );
  late final _scale = TextEditingController(text: _number(widget.style.scale));
  late final _extensionOffset = TextEditingController(
    text: _number(widget.style.extensionLineOffset),
  );
  late final _extensionExtend = TextEditingController(
    text: _number(widget.style.extensionLineExtend),
  );
  late final _textGap = TextEditingController(
    text: _number(widget.style.textGap),
  );
  late String _textStyle = widget.style.textStyle;
  late bool _current = widget.makeCurrent;
  String? _error;

  Iterable<TextEditingController> get _controllers => [
    _textHeight,
    _arrowSize,
    _decimals,
    _scale,
    _extensionOffset,
    _extensionExtend,
    _textGap,
  ];

  @override
  void initState() {
    super.initState();
    for (final controller in _controllers) {
      controller.addListener(_validate);
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _validate() {
    final textHeight = double.tryParse(_textHeight.text.trim());
    final arrowSize = double.tryParse(_arrowSize.text.trim());
    final decimals = int.tryParse(_decimals.text.trim());
    final scale = double.tryParse(_scale.text.trim());
    final offset = double.tryParse(_extensionOffset.text.trim());
    final extend = double.tryParse(_extensionExtend.text.trim());
    final gap = double.tryParse(_textGap.text.trim());
    final l10n = context.l10n;
    final error =
        textHeight == null ||
            arrowSize == null ||
            decimals == null ||
            scale == null ||
            offset == null ||
            extend == null ||
            gap == null
        ? l10n.enter_a_number
        : textHeight <= 0 || arrowSize <= 0 || scale <= 0
        ? l10n.number_greater_than_zero
        : offset < 0 || extend < 0 || gap < 0
        ? l10n.number_zero_or_greater
        : decimals < 0 || decimals > 8
        ? l10n.dimension_decimals_range
        : null;
    if (error == _error) return;
    setState(() => _error = error);
  }

  void _apply() {
    if (_error != null) return;
    Navigator.of(context).pop({
      'name': widget.style.name,
      'textHeight': double.parse(_textHeight.text.trim()),
      'arrowSize': double.parse(_arrowSize.text.trim()),
      'decimalPlaces': int.parse(_decimals.text.trim()),
      'scale': double.parse(_scale.text.trim()),
      'extensionOffset': double.parse(_extensionOffset.text.trim()),
      'extensionExtend': double.parse(_extensionExtend.text.trim()),
      'textGap': double.parse(_textGap.text.trim()),
      'textStyle': _textStyle,
      'current': _current,
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = widget.tokens;
    final l10n = context.l10n;
    return AlertDialog(
      backgroundColor: tokens.surfaceOverlay,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(FanCadTokens.radiusLarge),
        side: BorderSide(color: tokens.borderStrong),
      ),
      title: Text(widget.title, style: tokens.bodyStyle.copyWith(fontSize: 15)),
      content: SizedBox(
        width: 500,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 560),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SettingsLabeledRow(
                  label: l10n.style,
                  child: Text(widget.style.name, style: tokens.monoStyle),
                ),
                _gap(),
                _numberRow(
                  keyName: 'dim-style-text-height',
                  label: l10n.text_height,
                  controller: _textHeight,
                ),
                _gap(),
                _numberRow(
                  keyName: 'dim-style-arrow-size',
                  label: l10n.arrow_size,
                  controller: _arrowSize,
                ),
                _gap(),
                _numberRow(
                  keyName: 'dim-style-decimals',
                  label: l10n.decimal_places,
                  controller: _decimals,
                  integer: true,
                ),
                _gap(),
                _numberRow(
                  keyName: 'dim-style-scale',
                  label: l10n.scale,
                  controller: _scale,
                ),
                _gap(),
                _numberRow(
                  keyName: 'dim-style-extension-offset',
                  label: l10n.extension_offset,
                  controller: _extensionOffset,
                ),
                _gap(),
                _numberRow(
                  keyName: 'dim-style-extension-extend',
                  label: l10n.extension_extend,
                  controller: _extensionExtend,
                ),
                _gap(),
                _numberRow(
                  keyName: 'dim-style-text-gap',
                  label: l10n.text_gap,
                  controller: _textGap,
                ),
                _gap(),
                SettingsLabeledRow(
                  label: l10n.text_style,
                  child: SettingsDropdown<String>(
                    key: const Key('dim-style-text-style'),
                    value: _textStyle,
                    options: [
                      for (final name in widget.textStyles)
                        SettingsDropdownOption(value: name, label: name),
                    ],
                    onChanged: (name) => setState(() => _textStyle = name),
                  ),
                ),
                _gap(),
                SettingsToggle(
                  key: const Key('dim-style-current'),
                  label: l10n.make_current,
                  value: _current,
                  onChanged: (value) => setState(() => _current = value),
                ),
                if (_error != null) ...[
                  _gap(),
                  Text(
                    _error!,
                    style: tokens.labelStyle.copyWith(color: tokens.danger),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          key: const Key('dim-style-cancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel, style: tokens.bodyStyle),
        ),
        FilledButton(
          key: const Key('dim-style-apply'),
          onPressed: _error == null ? _apply : null,
          child: Text(l10n.apply),
        ),
      ],
    );
  }

  Widget _numberRow({
    required String keyName,
    required String label,
    required TextEditingController controller,
    bool integer = false,
  }) => SettingsLabeledRow(
    label: label,
    child: SettingsTextField(
      key: Key(keyName),
      controller: controller,
      keyboardType: TextInputType.numberWithOptions(
        decimal: !integer,
        signed: !integer,
      ),
    ),
  );

  Widget _gap() => const SizedBox(height: FanCadTokens.space2);

  static String _number(double value) {
    final text = value.toStringAsFixed(4);
    return text.contains('.') ? text.replaceFirst(RegExp(r'\.?0+$'), '') : text;
  }
}
