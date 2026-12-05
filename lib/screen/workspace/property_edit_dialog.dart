import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../widgets/tokens.dart';
import '../widgets/widgets.dart';

/// A single text value, opened from one property row.
Future<String?> showPropertyTextDialog(
  BuildContext context, {
  required String title,
  required String initialValue,
  String? hintText,
  bool multiline = false,
  bool allowEmpty = true,
}) {
  final tokens = context.tokens;
  return showDialog<String>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.4),
    builder: (context) => _PropertyTextDialog(
      title: title,
      initialValue: initialValue,
      hintText: hintText,
      multiline: multiline,
      allowEmpty: allowEmpty,
      tokens: tokens,
    ),
  );
}

/// A name for a block, layout or other named drawing object.
Future<String?> showPropertyNameDialog(
  BuildContext context, {
  required String title,
  required String initialValue,
  String? hintText,
}) => showPropertyTextDialog(
  context,
  title: title,
  initialValue: initialValue,
  hintText: hintText,
  allowEmpty: false,
);

/// One numeric property value.
Future<double?> showPropertyNumberDialog(
  BuildContext context, {
  required String title,
  required double initialValue,
  String? unit,
  bool positive = false,
  bool nonNegative = false,
}) {
  final tokens = context.tokens;
  return showDialog<double>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.4),
    builder: (context) => _PropertyNumberDialog(
      title: title,
      initialValue: initialValue,
      unit: unit,
      positive: positive,
      nonNegative: nonNegative,
      tokens: tokens,
    ),
  );
}

class _PropertyTextDialog extends StatefulWidget {
  const _PropertyTextDialog({
    required this.title,
    required this.initialValue,
    required this.hintText,
    required this.multiline,
    required this.allowEmpty,
    required this.tokens,
  });

  final String title;
  final String initialValue;
  final String? hintText;
  final bool multiline;
  final bool allowEmpty;
  final FanCadTokens tokens;

  @override
  State<_PropertyTextDialog> createState() => _PropertyTextDialogState();
}

class _PropertyTextDialogState extends State<_PropertyTextDialog> {
  late final TextEditingController _controller;
  late final FocusNode _focus;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
    _controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: widget.initialValue.length,
    );
    _focus = FocusNode(debugLabel: 'property-text-edit');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _submit() {
    final value = _controller.text;
    if (!widget.allowEmpty && value.trim().isEmpty) {
      setState(() => _error = context.l10n.value_required);
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = widget.tokens;
    final l10n = context.l10n;
    final field = widget.multiline
        ? Container(
            padding: const EdgeInsets.symmetric(
              horizontal: FanCadTokens.space2,
              vertical: FanCadTokens.space1,
            ),
            decoration: BoxDecoration(
              color: tokens.surfaceRaised,
              borderRadius: BorderRadius.circular(FanCadTokens.radius),
              border: Border.all(color: tokens.borderStrong),
            ),
            child: TextField(
              key: const Key('property-edit-field'),
              controller: _controller,
              focusNode: _focus,
              maxLines: 6,
              minLines: 4,
              keyboardType: TextInputType.multiline,
              textInputAction: TextInputAction.newline,
              style: tokens.monoStyle,
              cursorColor: tokens.accent,
              cursorWidth: 1.5,
              decoration: InputDecoration(
                isDense: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                hintText: widget.hintText,
              ),
            ),
          )
        : SettingsTextField(
            key: const Key('property-edit-field'),
            controller: _controller,
            focusNode: _focus,
            hintText: widget.hintText,
            onSubmitted: (_) => _submit(),
          );
    return AlertDialog(
      backgroundColor: tokens.surfaceOverlay,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(FanCadTokens.radiusLarge),
        side: BorderSide(color: tokens.borderStrong),
      ),
      title: Text(widget.title, style: tokens.bodyStyle.copyWith(fontSize: 15)),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            field,
            if (_error != null) ...[
              const SizedBox(height: FanCadTokens.space1),
              Text(
                _error!,
                style: tokens.labelStyle.copyWith(color: tokens.danger),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const Key('property-edit-cancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel, style: tokens.bodyStyle),
        ),
        FilledButton(
          key: const Key('property-edit-apply'),
          onPressed: _submit,
          child: Text(l10n.apply),
        ),
      ],
    );
  }
}

class _PropertyNumberDialog extends StatefulWidget {
  const _PropertyNumberDialog({
    required this.title,
    required this.initialValue,
    required this.unit,
    required this.positive,
    required this.nonNegative,
    required this.tokens,
  });

  final String title;
  final double initialValue;
  final String? unit;
  final bool positive;
  final bool nonNegative;
  final FanCadTokens tokens;

  @override
  State<_PropertyNumberDialog> createState() => _PropertyNumberDialogState();
}

class _PropertyNumberDialogState extends State<_PropertyNumberDialog> {
  late final TextEditingController _controller;
  late final FocusNode _focus;
  String? _error;
  double? _value;

  @override
  void initState() {
    super.initState();
    final initial = _numberText(widget.initialValue);
    _controller = TextEditingController(text: initial);
    _controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: initial.length,
    );
    _focus = FocusNode(debugLabel: 'property-number-edit');
    _value = widget.initialValue;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _validate(String raw) {
    final text = raw.trim();
    final value = double.tryParse(text);
    final l10n = context.l10n;
    final error = switch (value) {
      null || double.infinity || double.negativeInfinity =>
        text.isEmpty ? l10n.value_required : l10n.enter_a_number,
      _ when widget.positive && value <= 0 => l10n.number_greater_than_zero,
      _ when widget.nonNegative && value < 0 => l10n.number_zero_or_greater,
      _ => null,
    };
    setState(() {
      _value = error == null ? value : null;
      _error = error;
    });
  }

  void _submit() {
    final value = _value;
    if (value == null) return;
    Navigator.of(context).pop(value);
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
        width: 340,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: SettingsTextField(
                    key: const Key('property-edit-field'),
                    controller: _controller,
                    focusNode: _focus,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    onChanged: _validate,
                    onSubmitted: (_) => _submit(),
                  ),
                ),
                if (widget.unit != null) ...[
                  const SizedBox(width: FanCadTokens.space2),
                  Text(widget.unit!, style: tokens.labelStyle),
                ],
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: FanCadTokens.space1),
              Text(
                _error!,
                style: tokens.labelStyle.copyWith(color: tokens.danger),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const Key('property-edit-cancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel, style: tokens.bodyStyle),
        ),
        FilledButton(
          key: const Key('property-edit-apply'),
          onPressed: _value == null ? null : _submit,
          child: Text(l10n.apply),
        ),
      ],
    );
  }

  static String _numberText(double value) {
    final text = value.toStringAsFixed(4);
    return text.contains('.') ? text.replaceFirst(RegExp(r'\.?0+$'), '') : text;
  }
}
