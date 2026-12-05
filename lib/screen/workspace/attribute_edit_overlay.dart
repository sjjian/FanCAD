import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';
import 'package:fancad_widget/fancad_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/l10n.dart';
import '../widgets/widgets.dart';
import 'attribute_edit_form.dart';

/// A block reference's per-reference values, edited in the same floating
/// window as TEXT and ATTDEF.
///
/// A definition with no ATTDEF still opens, with a short empty state, so a
/// double-click always explains why there is nothing to fill.
class AttributeEditOverlay extends StatefulWidget {
  const AttributeEditOverlay({
    super.key,
    required this.entity,
    required this.document,
    required this.viewport,
    this.anchor,
    required this.onCommit,
    required this.onCancel,
    this.onEditBlock,
  });

  final InsertEntity entity;
  final CadDocument document;
  final CadViewport viewport;

  /// World point under the double-click. The card's top-left sits here.
  final Vec2? anchor;

  final ValueChanged<Map<String, String>> onCommit;
  final VoidCallback onCancel;

  /// Opens the block definition this reference uses. Null when the name is
  /// not an editable block, such as an anonymous or external reference.
  final ValueChanged<Map<String, String>>? onEditBlock;

  @override
  State<AttributeEditOverlay> createState() => _AttributeEditOverlayState();
}

class _AttributeEditOverlayState extends State<AttributeEditOverlay> {
  final GlobalKey<AttributeEditFormState> _formKey = GlobalKey();
  late final List<AttributeEditField> _fields;

  @override
  void initState() {
    super.initState();
    _fields = attributeEditFields(widget.document, widget.entity);
  }

  Map<String, String> _values() =>
      _formKey.currentState?.changedValues() ?? const {};

  void _save() => widget.onCommit(_values());

  void _editBlock() {
    final onEditBlock = widget.onEditBlock;
    if (onEditBlock == null) return;
    onEditBlock(_values());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tokens = context.tokens;
    final empty = _fields.isEmpty;
    final name = widget.entity.blockName.trim();
    return FanCadCanvasWindow(
      title: empty
          ? (name.isEmpty ? l10n.block : l10n.block_reference_title(name))
          : l10n.edit_object_window(widget.entity.displayId),
      origin: widget.viewport.toScreen(widget.anchor ?? widget.entity.position),
      bounds: widget.viewport.size,
      initialSize: empty ? const Size(420, 260) : const Size(520, 380),
      minSize: empty ? const Size(340, 220) : const Size(360, 220),
      closeTooltip: l10n.close,
      onClose: widget.onCancel,
      onBarrierTap: empty ? widget.onCancel : _save,
      name: 'attribute-editor',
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
        child: empty
            ? FanCadEmpty(
                key: const Key('block-no-attributes'),
                icon: Icons.widgets_outlined,
                message: l10n.block_no_editable_attributes,
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(FanCadTokens.space4),
                child: AttributeEditForm(
                  key: _formKey,
                  fields: _fields,
                  autofocus: true,
                ),
              ),
      ),
    );
  }

  Widget _footer(AppLocalizations l10n, FanCadTokens tokens) {
    final empty = _fields.isEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: FanCadTokens.space4,
        vertical: FanCadTokens.space2,
      ),
      child: Row(
        children: [
          if (widget.onEditBlock != null)
            Tooltip(
              message: l10n.attribute_edit_block_hint,
              child: OutlinedButton(
                key: const Key('attribute-edit-block'),
                style: fanCadSecondaryActionStyle(tokens),
                onPressed: _editBlock,
                child: Text(l10n.command_block_edit, style: tokens.bodyStyle),
              ),
            ),
          const Spacer(),
          OutlinedButton(
            key: const Key('attribute-edit-cancel'),
            style: fanCadSecondaryActionStyle(tokens),
            onPressed: widget.onCancel,
            child: Text(
              empty ? l10n.close : l10n.cancel,
              style: tokens.bodyStyle,
            ),
          ),
          if (!empty) ...[
            const SizedBox(width: FanCadTokens.space2),
            FilledButton(
              key: const Key('attribute-edit-save'),
              style: fanCadPrimaryActionStyle(),
              onPressed: _save,
              child: Text(l10n.save),
            ),
          ],
        ],
      ),
    );
  }
}
