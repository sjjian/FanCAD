import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';
import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../widgets/tokens.dart';
import '../widgets/widgets.dart';
import 'cad_color_picker.dart';

/// New or existing layer values, ready for `layer.new` or `layer.update`.
Future<Map<String, Object?>?> showLayerEditor(
  BuildContext context, {
  required CadDocument document,
  LayerDef? layer,
}) {
  final tokens = context.tokens;
  return showFanCadFormWindow<Map<String, Object?>>(
    context: context,
    builder: (_) =>
        _LayerEditorDialog(document: document, layer: layer, tokens: tokens),
  );
}

class _LayerEditorDialog extends StatefulWidget {
  const _LayerEditorDialog({
    required this.document,
    required this.layer,
    required this.tokens,
  });

  final CadDocument document;
  final LayerDef? layer;
  final FanCadTokens tokens;

  @override
  State<_LayerEditorDialog> createState() => _LayerEditorDialogState();
}

class _LayerEditorDialogState extends State<_LayerEditorDialog> {
  late final TextEditingController _name;
  late CadColor _color;
  late String _lineType;
  late int _lineWeight;
  late bool _visible;
  late bool _frozen;
  late bool _locked;
  late bool _plottable;
  late bool _makeCurrent;
  late final TextEditingController _transparency;
  String? _error;

  bool get _editing => widget.layer != null;
  bool get _reserved {
    final name = widget.layer?.name ?? '';
    return name == '0' || name.toLowerCase() == 'defpoints';
  }

  bool get _isCurrent =>
      widget.layer != null &&
      widget.document.currentLayer == widget.layer!.name;

  @override
  void initState() {
    super.initState();
    final layer = widget.layer;
    _name = TextEditingController(text: layer?.name ?? _uniqueName());
    _color = layer?.color ?? const CadColor.indexed(7);
    _lineType = layer?.lineType ?? 'Continuous';
    _lineWeight = layer?.lineWeight ?? LineWeight.byDefault;
    _visible = layer?.visible ?? true;
    _frozen = layer?.frozen ?? false;
    _locked = layer?.locked ?? false;
    _plottable = layer?.plottable ?? true;
    _makeCurrent = !(layer?.frozen ?? false);
    _transparency = TextEditingController(text: '${layer?.transparency ?? 0}');
    _transparency.addListener(_validate);
  }

  @override
  void dispose() {
    _name.dispose();
    _transparency.dispose();
    super.dispose();
  }

  String _uniqueName() {
    for (var index = 1; ; index++) {
      final candidate = 'Layer$index';
      final taken = widget.document.layers.keys.any(
        (name) => name.toLowerCase() == candidate.toLowerCase(),
      );
      if (!taken) return candidate;
    }
  }

  void _validate() {
    final value = int.tryParse(_transparency.text.trim());
    final l10n = context.l10n;
    final error = value == null
        ? l10n.enter_a_number
        : value < 0 || value > 90
        ? l10n.transparency_range
        : null;
    if (error == _error) return;
    setState(() => _error = error);
  }

  Future<void> _pickColor() async {
    final picked = await showCadColorDialog(context, initial: _color);
    if (picked == null || !mounted) return;
    setState(() => _color = picked);
  }

  void _submit() {
    final trimmed = _name.text.trim();
    final l10n = context.l10n;
    if (trimmed.isEmpty) {
      setState(() => _error = l10n.value_required);
      return;
    }
    if (_reserved && trimmed != widget.layer!.name) {
      setState(() => _error = l10n.layer_reserved_name);
      return;
    }
    if (RegExp(r'[<>/\\":;?*|=]').hasMatch(trimmed)) {
      setState(() => _error = l10n.layer_name_invalid);
      return;
    }
    final clash = widget.document.layers.keys.any(
      (name) =>
          name.toLowerCase() == trimmed.toLowerCase() &&
          name.toLowerCase() != widget.layer?.name.toLowerCase(),
    );
    if (clash) {
      setState(() => _error = l10n.layer_already_exists(trimmed));
      return;
    }
    final transparency = int.tryParse(_transparency.text.trim());
    if (transparency == null || transparency < 0 || transparency > 90) {
      setState(() {
        _error = transparency == null
            ? l10n.enter_a_number
            : l10n.transparency_range;
      });
      return;
    }
    if (_isCurrent && _frozen) {
      setState(() => _error = l10n.current_layer_cannot_freeze);
      return;
    }
    if (_frozen && _makeCurrent) {
      setState(() => _error = l10n.frozen_layer_not_current);
      return;
    }
    Navigator.of(context).pop({
      if (_editing) ...{
        'name': widget.layer!.name,
        'newName': trimmed,
      } else ...{
        'name': trimmed,
      },
      'color': cadColorToJson(_color),
      'lineType': _lineType,
      'lineWeight': _lineWeightArgument(_lineWeight),
      'plottable': _plottable,
      'transparency': transparency,
      'visible': _visible,
      'frozen': _frozen,
      'locked': _locked,
      'makeCurrent': _makeCurrent && !_frozen,
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = widget.tokens;
    final l10n = context.l10n;
    final palette = tokens.isDark ? AciPalette.dark : AciPalette.light;
    final lineTypes = _lineTypeNames(widget.document);
    final weights = _lineWeights();
    return FanCadFormWindow(
      name: 'layer-editor',
      title: _editing ? l10n.edit_layer : l10n.new_layer,
      initialSize: const Size(520, 620),
      minSize: const Size(420, 360),
      maxSize: const Size(620, 760),
      footer: FanCadFormFooter(
        cancelKey: const Key('layer-editor-cancel'),
        actionKey: const Key('layer-editor-save'),
        actionLabel: l10n.save,
        onCancel: () => Navigator.of(context).pop(),
        onAction: _error == null ? _submit : null,
        error: _error,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(FanCadTokens.space4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SettingsLabeledRow(
              label: l10n.layer_name,
              child: SettingsTextField(
                key: const Key('layer-editor-name'),
                controller: _name,
                readOnly: _reserved,
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
              ),
            ),
            _gap(),
            SettingsLabeledRow(
              label: l10n.colour,
              child: _ColorField(
                key: const Key('layer-editor-colour'),
                color: palette.colorOf(_color),
                caption: _colourCaption(_color),
                onTap: _pickColor,
              ),
            ),
            _gap(),
            SettingsLabeledRow(
              label: l10n.line_type,
              child: SettingsDropdown<String>(
                key: const Key('layer-editor-linetype'),
                value: lineTypes.contains(_lineType)
                    ? _lineType
                    : lineTypes.first,
                options: [
                  for (final name in lineTypes)
                    SettingsDropdownOption(value: name, label: name),
                ],
                onChanged: (value) => setState(() => _lineType = value),
              ),
            ),
            _gap(),
            SettingsLabeledRow(
              label: l10n.lineweight,
              child: SettingsDropdown<int>(
                key: const Key('layer-editor-lineweight'),
                value: _lineWeight,
                options: [
                  for (final weight in weights)
                    SettingsDropdownOption(
                      value: weight,
                      label: _lineWeightLabel(l10n, weight),
                    ),
                ],
                onChanged: (value) => setState(() => _lineWeight = value),
              ),
            ),
            _gap(),
            SettingsLabeledRow(
              label: l10n.layer_transparency,
              child: SettingsTextField(
                key: const Key('layer-editor-transparency'),
                controller: _transparency,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: false,
                ),
              ),
            ),
            _gap(),
            SettingsToggle(
              key: const Key('layer-editor-visible'),
              label: l10n.layer_visible,
              value: _visible,
              onChanged: (value) => setState(() => _visible = value),
            ),
            _gap(),
            SettingsToggle(
              key: const Key('layer-editor-frozen'),
              label: l10n.layer_frozen,
              value: _frozen,
              enabled: !_isCurrent,
              tooltip: _isCurrent ? l10n.current_layer_cannot_freeze : null,
              onChanged: (value) => setState(() {
                _frozen = value;
                if (value) _makeCurrent = false;
              }),
            ),
            _gap(),
            SettingsToggle(
              key: const Key('layer-editor-locked'),
              label: l10n.lock_layer,
              value: _locked,
              onChanged: (value) => setState(() => _locked = value),
            ),
            _gap(),
            SettingsToggle(
              key: const Key('layer-editor-plottable'),
              label: l10n.layer_plottable,
              value: _plottable,
              onChanged: (value) => setState(() => _plottable = value),
            ),
            _gap(),
            SettingsToggle(
              key: const Key('layer-editor-make-current'),
              label: l10n.set_as_current,
              value: _makeCurrent || _isCurrent,
              enabled: !_isCurrent && !_frozen,
              tooltip: _isCurrent
                  ? l10n.already_current
                  : _frozen
                  ? l10n.frozen_layer_not_current
                  : null,
              onChanged: (value) => setState(() => _makeCurrent = value),
            ),
          ],
        ),
      ),
    );
  }

  Widget _gap() => const SizedBox(height: FanCadTokens.space2);

  static List<String> _lineTypeNames(CadDocument document) {
    final names = <String>[];
    final seen = <String>{};
    for (final definition in document.lineTypes.values) {
      if (seen.add(definition.name.toLowerCase())) names.add(definition.name);
    }
    for (final definition in LineTypeDef.builtins) {
      if (seen.add(definition.name.toLowerCase())) names.add(definition.name);
    }
    names.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return names.isEmpty ? const ['Continuous'] : names;
  }

  static List<int> _lineWeights() => [
    LineWeight.byLayer,
    LineWeight.byBlock,
    LineWeight.byDefault,
    LineWeight.zero,
    ...LineWeight.dwgLayerWeights.where((weight) => weight > 0),
  ];

  static String _lineWeightLabel(AppLocalizations l10n, int weight) {
    if (weight == LineWeight.byLayer) return l10n.by_layer;
    if (weight == LineWeight.byBlock) return l10n.by_block;
    if (weight == LineWeight.byDefault) return l10n.default_value;
    if (weight == LineWeight.zero) return l10n.hairline;
    return '${LineWeight.toMillimetres(weight)} mm';
  }

  static String _lineWeightArgument(int weight) => switch (weight) {
    LineWeight.byLayer => 'ByLayer',
    LineWeight.byBlock => 'ByBlock',
    LineWeight.byDefault => 'Default',
    LineWeight.zero => 'hairline',
    _ => '${LineWeight.toMillimetres(weight)}mm',
  };

  static String _colourCaption(CadColor color) => switch (color.kind) {
    ColorKind.byLayer => 'ByLayer',
    ColorKind.byBlock => 'ByBlock',
    ColorKind.indexed => '${color.value}',
    ColorKind.trueColor => '#${color.value.toRadixString(16).padLeft(6, '0')}',
  };
}

class _ColorField extends StatelessWidget {
  const _ColorField({
    super.key,
    required this.color,
    required this.caption,
    required this.onTap,
  });

  final Color color;
  final String caption;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: FanCadTokens.space2),
        decoration: BoxDecoration(
          color: tokens.surfaceRaised,
          borderRadius: BorderRadius.circular(FanCadTokens.radius),
          border: Border.all(color: tokens.borderStrong),
        ),
        child: Row(
          children: [
            CadColorSwatch(color, size: 14),
            const SizedBox(width: FanCadTokens.space2),
            Expanded(child: Text(caption, style: tokens.bodyStyle)),
            Icon(
              Icons.palette_outlined,
              size: FanCadTokens.iconSmall,
              color: tokens.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}
