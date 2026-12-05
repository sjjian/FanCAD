import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../widgets/dialog_buttons.dart';
import '../widgets/tokens.dart';
import 'attribute_edit_form.dart';

/// Changed tag → value, or null when the dialog is dismissed.
Future<Map<String, String>?> showAttributeEditDialog(
  BuildContext context, {
  required String blockName,
  required List<AttributeEditField> fields,
}) {
  final tokens = context.tokens;
  return showDialog<Map<String, String>>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.4),
    builder: (context) => AttributeEditDialog(
      blockName: blockName,
      fields: fields,
      tokens: tokens,
      onSave: (values) => Navigator.of(context).pop(values),
      onCancel: () => Navigator.of(context).pop(),
    ),
  );
}

/// Edits the values on one block reference. Constant rows stay as written.
class AttributeEditDialog extends StatefulWidget {
  const AttributeEditDialog({
    super.key,
    required this.blockName,
    required this.fields,
    required this.onSave,
    required this.onCancel,
    this.tokens,
  });

  final String blockName;
  final List<AttributeEditField> fields;
  final ValueChanged<Map<String, String>> onSave;
  final VoidCallback onCancel;

  /// Captured by [showAttributeEditDialog] so the route still paints in the
  /// shell theme. Tests pass the theme through [MaterialApp] instead.
  final FanCadTokens? tokens;

  @override
  State<AttributeEditDialog> createState() => _AttributeEditDialogState();
}

class _AttributeEditDialogState extends State<AttributeEditDialog> {
  final _formKey = GlobalKey<AttributeEditFormState>();

  void _save() {
    widget.onSave(_formKey.currentState?.changedValues() ?? const {});
  }

  @override
  Widget build(BuildContext context) {
    final tokens = widget.tokens ?? context.tokens;
    final l10n = context.l10n;
    return AlertDialog(
      backgroundColor: tokens.surfaceOverlay,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(FanCadTokens.radiusLarge),
        side: BorderSide(color: tokens.borderStrong),
      ),
      title: Text(
        l10n.command_edit_attedit,
        style: tokens.bodyStyle.copyWith(fontSize: 15),
      ),
      content: SizedBox(
        width: 480,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 360),
          child: SingleChildScrollView(
            child: AttributeEditForm(
              key: _formKey,
              title: widget.blockName,
              fields: widget.fields,
            ),
          ),
        ),
      ),
      actions: [
        OutlinedButton(
          style: fanCadSecondaryActionStyle(tokens),
          onPressed: widget.onCancel,
          child: Text(l10n.cancel, style: tokens.bodyStyle),
        ),
        FilledButton(
          key: const Key('attribute-edit-save'),
          style: fanCadPrimaryActionStyle(),
          onPressed: _save,
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
