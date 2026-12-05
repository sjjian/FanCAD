import 'package:fancad_core/fancad_core.dart';
import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../widgets/tokens.dart';
import '../widgets/widgets.dart';

/// New or existing layout values, ready for `layout.new` or `layout.update`.
Future<Map<String, Object?>?> showLayoutEditor(
  BuildContext context, {
  required CadDocument document,
  Layout? layout,
}) {
  return showFanCadFormWindow<Map<String, Object?>>(
    context: context,
    builder: (_) => _LayoutEditorDialog(document: document, layout: layout),
  );
}

class _LayoutEditorDialog extends StatefulWidget {
  const _LayoutEditorDialog({required this.document, required this.layout});

  final CadDocument document;
  final Layout? layout;

  @override
  State<_LayoutEditorDialog> createState() => _LayoutEditorDialogState();
}

class _LayoutEditorDialogState extends State<_LayoutEditorDialog> {
  late final TextEditingController _name;
  late final TextEditingController _width;
  late final TextEditingController _height;
  late bool _landscape;
  late bool _makeActive;
  String? _error;

  bool get _editing => widget.layout != null;
  bool get _isActive =>
      widget.layout != null &&
      widget.document.activeLayoutName == widget.layout!.name;

  @override
  void initState() {
    super.initState();
    final layout = widget.layout;
    _name = TextEditingController(text: layout?.name ?? _uniqueName());
    _width = TextEditingController(text: _number(layout?.paperWidth ?? 297));
    _height = TextEditingController(text: _number(layout?.paperHeight ?? 210));
    _landscape = (layout?.paperWidth ?? 297) >= (layout?.paperHeight ?? 210);
    _makeActive = layout == null || _isActive;
    _width.addListener(_validate);
    _height.addListener(_validate);
  }

  @override
  void dispose() {
    _name.dispose();
    _width.dispose();
    _height.dispose();
    super.dispose();
  }

  String _uniqueName() {
    for (var index = 1; ; index++) {
      final candidate = 'Layout$index';
      final exists = widget.document.layouts.any(
        (layout) => layout.name.toLowerCase() == candidate.toLowerCase(),
      );
      if (!exists) return candidate;
    }
  }

  void _validate() {
    final width = double.tryParse(_width.text.trim());
    final height = double.tryParse(_height.text.trim());
    final l10n = context.l10n;
    final error = width == null || height == null
        ? l10n.enter_a_number
        : width <= 0 || height <= 0
        ? l10n.number_greater_than_zero
        : null;
    if (error == _error) return;
    setState(() => _error = error);
  }

  void _setOrientation(bool landscape) {
    if (_landscape == landscape) return;
    final width = _width.text;
    final height = _height.text;
    setState(() {
      _landscape = landscape;
      _width.text = height;
      _height.text = width;
    });
    _validate();
  }

  void _submit() {
    final trimmed = _name.text.trim();
    final l10n = context.l10n;
    if (trimmed.isEmpty) {
      setState(() => _error = l10n.value_required);
      return;
    }
    if (trimmed.toLowerCase() == 'model') {
      setState(() => _error = l10n.model_is_reserved);
      return;
    }
    final clash = widget.document.layouts.any(
      (layout) =>
          layout.name.toLowerCase() == trimmed.toLowerCase() &&
          layout.name.toLowerCase() != widget.layout?.name.toLowerCase(),
    );
    if (clash) {
      setState(() => _error = l10n.layout_already_exists(trimmed));
      return;
    }
    final width = double.tryParse(_width.text.trim());
    final height = double.tryParse(_height.text.trim());
    if (width == null || height == null || width <= 0 || height <= 0) {
      setState(() {
        _error = width == null || height == null
            ? l10n.enter_a_number
            : l10n.number_greater_than_zero;
      });
      return;
    }
    Navigator.of(context).pop({
      if (_editing) ...{
        'name': widget.layout!.name,
        'newName': trimmed,
      } else ...{
        'name': trimmed,
      },
      'width': width,
      'height': height,
      'makeActive': _makeActive,
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return FanCadFormWindow(
      name: 'layout-editor',
      title: _editing ? l10n.edit_layout : l10n.new_layout,
      initialSize: const Size(520, 520),
      minSize: const Size(420, 340),
      maxSize: const Size(620, 640),
      footer: FanCadFormFooter(
        cancelKey: const Key('layout-editor-cancel'),
        actionKey: const Key('layout-editor-save'),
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
              label: l10n.layout_name,
              child: SettingsTextField(
                key: const Key('layout-editor-name'),
                controller: _name,
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
              ),
            ),
            _gap(),
            SettingsLabeledRow(
              label: l10n.orientation,
              child: SettingsDropdown<bool>(
                key: const Key('layout-editor-orientation'),
                value: _landscape,
                options: [
                  SettingsDropdownOption(value: false, label: l10n.portrait),
                  SettingsDropdownOption(value: true, label: l10n.landscape),
                ],
                onChanged: _setOrientation,
              ),
            ),
            _gap(),
            SettingsLabeledRow(
              label: l10n.paper_width,
              child: SettingsTextField(
                key: const Key('layout-editor-width'),
                controller: _width,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
              ),
            ),
            _gap(),
            SettingsLabeledRow(
              label: l10n.paper_height,
              child: SettingsTextField(
                key: const Key('layout-editor-height'),
                controller: _height,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
              ),
            ),
            _gap(),
            SettingsToggle(
              key: const Key('layout-editor-make-active'),
              label: l10n.set_active_layout,
              value: _makeActive || _isActive,
              enabled: !_isActive,
              tooltip: _isActive ? l10n.already_active_layout : null,
              onChanged: (value) => setState(() => _makeActive = value),
            ),
          ],
        ),
      ),
    );
  }

  Widget _gap() => const SizedBox(height: FanCadTokens.space2);

  static String _number(double value) {
    final text = value.toStringAsFixed(4);
    return text.contains('.') ? text.replaceFirst(RegExp(r'\.?0+$'), '') : text;
  }
}
