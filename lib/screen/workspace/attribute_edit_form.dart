import 'package:fancad_core/fancad_core.dart';
import 'package:flutter/material.dart';

import '../widgets/widgets.dart';

/// One row in an attribute editor.
class AttributeEditField {
  const AttributeEditField({
    required this.tag,
    required this.label,
    required this.value,
    this.constant = false,
  });

  final String tag;
  final String label;
  final String value;
  final bool constant;
}

/// Prompt when the definition has one, otherwise the tag, with text codes expanded.
String attributeEditLabel(AttdefEntity def) {
  final raw = def.prompt.isEmpty ? def.tag : def.prompt;
  return decodeMTextPlain(expandDxfTextCodes(raw));
}

/// Rows for [insert], in block-definition order.
List<AttributeEditField> attributeEditFields(
  CadDocument document,
  InsertEntity insert,
) => [
  for (final def in document.attdefsOf(insert.blockName))
    AttributeEditField(
      tag: def.tag,
      label: attributeEditLabel(def),
      value: insert.attributeValue(def.tag, def.defaultValue),
      constant: def.constant,
    ),
];

/// The fields shared by the modal insert prompt and the canvas attribute
/// window. The shell owns the actions; this widget owns the values.
class AttributeEditForm extends StatefulWidget {
  const AttributeEditForm({
    super.key,
    required this.fields,
    this.title,
    this.autofocus = false,
  });

  /// Optional heading above the fields. The canvas window names the object in
  /// its title bar, so it leaves this empty.
  final String? title;
  final List<AttributeEditField> fields;
  final bool autofocus;

  @override
  State<AttributeEditForm> createState() => AttributeEditFormState();
}

class AttributeEditFormState extends State<AttributeEditForm> {
  final _controllers = <String, TextEditingController>{};
  final _focusNodes = <String, FocusNode>{};

  @override
  void initState() {
    super.initState();
    for (final field in widget.fields) {
      _controllers[field.tag] = TextEditingController(text: field.value);
      if (!field.constant) {
        _focusNodes[field.tag] = FocusNode(
          debugLabel: 'attribute-edit-${field.tag}',
        );
      }
    }
    if (widget.autofocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        for (final field in widget.fields) {
          final node = _focusNodes[field.tag];
          if (node != null) {
            node.requestFocus();
            break;
          }
        }
      });
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    for (final node in _focusNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  /// Only fields whose text differs from the value the form opened with.
  Map<String, String> changedValues() {
    final changed = <String, String>{};
    for (final field in widget.fields) {
      if (field.constant) continue;
      final text = _controllers[field.tag]?.text ?? field.value;
      if (text != field.value) changed[field.tag] = text;
    }
    return changed;
  }

  @override
  Widget build(BuildContext context) {
    final rows = [
      for (final field in widget.fields)
        SettingsLabeledRow(
          label: field.label,
          child: SettingsTextField(
            key: Key('attribute-edit-${field.tag}'),
            controller: _controllers[field.tag]!,
            focusNode: _focusNodes[field.tag],
            readOnly: field.constant,
          ),
        ),
    ];
    final title = widget.title;
    if (title != null) {
      return SettingsSection(title: title, children: rows);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const SizedBox(height: SettingsSection.itemGap),
          rows[i],
        ],
      ],
    );
  }
}
