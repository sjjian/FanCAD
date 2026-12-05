import 'package:fancad_core/fancad_core.dart';
import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../widgets/tokens.dart';
import '../widgets/widgets.dart';

/// Common page setup values for one paper layout.
Future<Map<String, Object?>?> showPageSetupDialog(
  BuildContext context, {
  required String title,
  required Layout layout,
}) {
  final tokens = context.tokens;
  return showDialog<Map<String, Object?>>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.4),
    builder: (context) =>
        _PageSetupDialog(title: title, layout: layout, tokens: tokens),
  );
}

class _PageSetupDialog extends StatefulWidget {
  const _PageSetupDialog({
    required this.title,
    required this.layout,
    required this.tokens,
  });

  final String title;
  final Layout layout;
  final FanCadTokens tokens;

  @override
  State<_PageSetupDialog> createState() => _PageSetupDialogState();
}

class _PageSetupDialogState extends State<_PageSetupDialog> {
  late final _width = TextEditingController(
    text: _number(widget.layout.paperWidth),
  );
  late final _height = TextEditingController(
    text: _number(widget.layout.paperHeight),
  );
  late final _scale = TextEditingController(
    text: _number(widget.layout.plotScale),
  );
  late var _rotation = widget.layout.plotRotation;
  late var _fit = widget.layout.plotFit;
  String? _error;

  @override
  void initState() {
    super.initState();
    _width.addListener(_validate);
    _height.addListener(_validate);
    _scale.addListener(_validate);
  }

  @override
  void dispose() {
    _width.dispose();
    _height.dispose();
    _scale.dispose();
    super.dispose();
  }

  void _validate() {
    final width = double.tryParse(_width.text.trim());
    final height = double.tryParse(_height.text.trim());
    final scale = double.tryParse(_scale.text.trim());
    final l10n = context.l10n;
    final error = width == null || height == null || scale == null
        ? l10n.enter_a_number
        : width <= 0 || height <= 0
        ? l10n.number_greater_than_zero
        : !_fit && scale <= 0
        ? l10n.number_greater_than_zero
        : null;
    if (error == _error) return;
    setState(() => _error = error);
  }

  void _apply() {
    if (_error != null) return;
    Navigator.of(context).pop({
      'name': widget.layout.name,
      'width': double.parse(_width.text.trim()),
      'height': double.parse(_height.text.trim()),
      'rotation': _rotation,
      'fit': _fit,
      if (!_fit) 'scale': double.parse(_scale.text.trim()),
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
                label: l10n.layouts,
                child: Text(widget.layout.name, style: tokens.monoStyle),
              ),
              _gap(),
              _numberRow(
                keyName: 'page-setup-width',
                label: l10n.paper_width,
                controller: _width,
              ),
              _gap(),
              _numberRow(
                keyName: 'page-setup-height',
                label: l10n.paper_height,
                controller: _height,
              ),
              _gap(),
              SettingsLabeledRow(
                label: l10n.plot_rotation,
                child: SettingsDropdown<int>(
                  key: const Key('page-setup-rotation'),
                  value: _rotation,
                  options: const [
                    SettingsDropdownOption(value: 0, label: '0°'),
                    SettingsDropdownOption(value: 90, label: '90°'),
                    SettingsDropdownOption(value: 180, label: '180°'),
                    SettingsDropdownOption(value: 270, label: '270°'),
                  ],
                  onChanged: (value) => setState(() => _rotation = value),
                ),
              ),
              _gap(),
              SettingsToggle(
                key: const Key('page-setup-fit'),
                label: l10n.fit_to_sheet,
                value: _fit,
                onChanged: (value) => setState(() {
                  _fit = value;
                  _validate();
                }),
              ),
              if (!_fit) ...[
                _gap(),
                _numberRow(
                  keyName: 'page-setup-scale',
                  label: l10n.scale,
                  controller: _scale,
                ),
              ],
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
          key: const Key('page-setup-cancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel, style: tokens.bodyStyle),
        ),
        FilledButton(
          key: const Key('page-setup-apply'),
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
  }) => SettingsLabeledRow(
    label: label,
    child: SettingsTextField(
      key: Key(keyName),
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
    ),
  );

  Widget _gap() => const SizedBox(height: FanCadTokens.space2);

  static String _number(double value) {
    final text = value.toStringAsFixed(4);
    return text.contains('.') ? text.replaceFirst(RegExp(r'\.?0+$'), '') : text;
  }
}
