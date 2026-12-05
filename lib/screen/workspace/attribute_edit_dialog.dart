import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../widgets/tokens.dart';
import '../widgets/widgets.dart';
import 'attribute_edit_form.dart';

/// Changed tag → value, or null when the dialog is dismissed.
Future<Map<String, String>?> showAttributeEditDialog(
  BuildContext context, {
  required String blockName,
  required List<AttributeEditField> fields,
}) {
  return showFanCadFormWindow<Map<String, String>>(
    context: context,
    builder: (context) => AttributeEditDialog(
      blockName: blockName,
      fields: fields,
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
  });

  final String blockName;
  final List<AttributeEditField> fields;
  final ValueChanged<Map<String, String>> onSave;
  final VoidCallback onCancel;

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
    final l10n = context.l10n;
    return FanCadFormWindow(
      name: 'attribute-editor-dialog',
      title: l10n.command_edit_attedit,
      initialSize: const Size(540, 460),
      minSize: const Size(420, 320),
      maxSize: const Size(680, 720),
      footer: FanCadFormFooter(
        cancelKey: const Key('attribute-edit-cancel'),
        actionKey: const Key('attribute-edit-save'),
        actionLabel: l10n.save,
        onCancel: widget.onCancel,
        onAction: _save,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(FanCadTokens.space4),
        child: AttributeEditForm(
          key: _formKey,
          title: widget.blockName,
          fields: widget.fields,
        ),
      ),
    );
  }
}
