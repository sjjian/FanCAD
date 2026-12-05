import 'package:fancad_core/fancad_core.dart';
import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../widgets/tokens.dart';
import '../widgets/widgets.dart';

/// New block values, ready for `edit.block`.
///
/// The dialog collects the name and description up front, then either places
/// the insert at the selection centre or leaves the base point to be picked on
/// the canvas after saving.
Future<Map<String, Object?>?> showBlockEditor(
  BuildContext context, {
  required CadDocument document,
  required List<int> selection,
}) {
  final tokens = context.tokens;
  return showFanCadFormWindow<Map<String, Object?>>(
    context: context,
    builder: (_) => _BlockEditorDialog(
      document: document,
      selection: selection,
      tokens: tokens,
    ),
  );
}

/// Asks for a name and optional description, then creates an empty block.
///
/// The visual flow currently only creates an empty definition; objects are
/// added inside the block editor afterwards.
Future<({String name, String description})?> showBlockCreateDialog(
  BuildContext context, {
  required CadDocument document,
}) {
  return showFanCadFormWindow<({String name, String description})>(
    context: context,
    builder: (_) => _NewBlockDialog(document: document),
  );
}

/// Edits a block name and description in one form.
Future<({String name, String description})?> showBlockPropertiesDialog(
  BuildContext context, {
  required CadDocument document,
  required BlockRecord block,
}) {
  return showFanCadFormWindow<({String name, String description})>(
    context: context,
    builder: (_) => _BlockPropertiesDialog(document: document, block: block),
  );
}

enum _BasePointMode { selectionCenter, pickOnCanvas }

class _NewBlockDialog extends StatefulWidget {
  const _NewBlockDialog({required this.document});

  final CadDocument document;

  @override
  State<_NewBlockDialog> createState() => _NewBlockDialogState();
}

class _NewBlockDialogState extends State<_NewBlockDialog> {
  late final TextEditingController _name;
  late final TextEditingController _description;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: _uniqueName());
    _description = TextEditingController();
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  String _uniqueName() {
    for (var index = 1; ; index++) {
      final candidate = 'Block$index';
      final taken = widget.document.blocks.keys.any(
        (name) => name.toUpperCase() == candidate.toUpperCase(),
      );
      if (!taken) return candidate;
    }
  }

  void _submit() {
    final trimmed = _name.text.trim();
    final l10n = context.l10n;
    final error = _blockNameError(l10n, widget.document, trimmed);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    final values = (name: trimmed, description: _description.text.trim());
    Navigator.of(context).pop(values);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return FanCadFormWindow(
      name: 'new-block-dialog',
      title: l10n.new_block,
      initialSize: const Size(480, 260),
      minSize: const Size(380, 220),
      maxSize: const Size(620, 380),
      footer: FanCadFormFooter(
        cancelKey: const Key('new-block-cancel'),
        actionKey: const Key('new-block-save'),
        actionLabel: l10n.save,
        onCancel: () => Navigator.of(context).pop(),
        onAction: _submit,
        error: _error,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(FanCadTokens.space4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SettingsLabeledRow(
              label: l10n.block_name,
              child: SettingsTextField(
                key: const Key('new-block-name'),
                controller: _name,
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
              ),
            ),
            const SizedBox(height: FanCadTokens.space2),
            SettingsLabeledRow(
              label: l10n.block_description,
              child: SettingsTextField(
                key: const Key('new-block-description'),
                controller: _description,
                hintText: l10n.block_description_optional,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BlockEditorDialog extends StatefulWidget {
  const _BlockEditorDialog({
    required this.document,
    required this.selection,
    required this.tokens,
  });

  final CadDocument document;
  final List<int> selection;
  final FanCadTokens tokens;

  @override
  State<_BlockEditorDialog> createState() => _BlockEditorDialogState();
}

class _BlockEditorDialogState extends State<_BlockEditorDialog> {
  late final TextEditingController _name;
  late final TextEditingController _description;
  late final Vec2? _center;
  late _BasePointMode _baseMode;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: _uniqueName());
    _description = TextEditingController();
    _center = _selectionCenter();
    _baseMode = _center == null
        ? _BasePointMode.pickOnCanvas
        : _BasePointMode.selectionCenter;
    _name.addListener(_clearError);
  }

  @override
  void dispose() {
    _name
      ..removeListener(_clearError)
      ..dispose();
    _description.dispose();
    super.dispose();
  }

  void _clearError() {
    if (_error != null) setState(() => _error = null);
  }

  String _uniqueName() {
    for (var index = 1; ; index++) {
      final candidate = 'Block$index';
      final taken = widget.document.blocks.keys.any(
        (name) => name.toUpperCase() == candidate.toUpperCase(),
      );
      if (!taken) return candidate;
    }
  }

  /// Centre of everything the selection can measure. Null when the selection
  /// has no finite bounds, in which case the only base point is a canvas pick.
  Vec2? _selectionCenter() {
    var box = const Bounds2.empty();
    for (final id in widget.selection) {
      final entity = widget.document.entity(id);
      if (entity == null) continue;
      final bounds = widget.document.boundsOfEntity(entity);
      if (bounds.isFinite && bounds.isNotEmpty) box = box.union(bounds);
    }
    return box.isFinite && box.isNotEmpty ? box.center : null;
  }

  void _submit() {
    final trimmed = _name.text.trim();
    final l10n = context.l10n;
    if (trimmed.isEmpty) {
      setState(() => _error = l10n.value_required);
      return;
    }
    if (trimmed.startsWith('*')) {
      setState(() => _error = l10n.block_name_reserved);
      return;
    }
    final taken = widget.document.blocks.keys.any(
      (name) => name.toUpperCase() == trimmed.toUpperCase(),
    );
    if (taken) {
      setState(() => _error = l10n.block_already_exists(trimmed));
      return;
    }
    final center = _center;
    Navigator.of(context).pop({
      'name': trimmed,
      'description': _description.text.trim(),
      if (_baseMode == _BasePointMode.selectionCenter && center != null)
        'base': [center.x, center.y],
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = widget.tokens;
    final l10n = context.l10n;
    return FanCadFormWindow(
      name: 'block-editor',
      title: l10n.new_block,
      initialSize: const Size(520, 520),
      minSize: const Size(420, 340),
      maxSize: const Size(620, 640),
      footer: FanCadFormFooter(
        cancelKey: const Key('block-editor-cancel'),
        actionKey: const Key('block-editor-save'),
        actionLabel: l10n.save,
        onCancel: () => Navigator.of(context).pop(),
        onAction: _submit,
        error: _error,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(FanCadTokens.space4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SettingsLabeledRow(
              label: l10n.block_name,
              child: SettingsTextField(
                key: const Key('block-editor-name'),
                controller: _name,
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
              ),
            ),
            _gap(),
            SettingsLabeledRow(
              label: l10n.block_description,
              child: SettingsTextField(
                key: const Key('block-editor-description'),
                controller: _description,
              ),
            ),
            _gap(),
            SettingsLabeledRow(
              label: l10n.block_base_point,
              child: SettingsDropdown<_BasePointMode>(
                key: const Key('block-editor-base'),
                value: _baseMode,
                options: [
                  if (_center != null)
                    SettingsDropdownOption(
                      value: _BasePointMode.selectionCenter,
                      label: l10n.block_base_selection_center,
                    ),
                  SettingsDropdownOption(
                    value: _BasePointMode.pickOnCanvas,
                    label: l10n.block_base_pick,
                  ),
                ],
                onChanged: (value) => setState(() => _baseMode = value),
              ),
            ),
            _gap(),
            Text(
              l10n.selected_count(widget.selection.length),
              style: tokens.labelStyle,
            ),
            const SizedBox(height: FanCadTokens.space1),
            Text(l10n.block_create_note, style: tokens.labelStyle),
          ],
        ),
      ),
    );
  }

  Widget _gap() => const SizedBox(height: FanCadTokens.space2);
}

/// Shared name validation for creating a block and editing its info.
String? _blockNameError(
  AppLocalizations l10n,
  CadDocument document,
  String name, {
  String? current,
}) {
  if (name.isEmpty) return l10n.value_required;
  if (name.startsWith('*')) return l10n.block_name_reserved;
  final key = name.toUpperCase();
  final owned = current?.toUpperCase();
  final taken = document.blocks.keys.any(
    (existing) =>
        existing.toUpperCase() == key && existing.toUpperCase() != owned,
  );
  if (taken) return l10n.block_already_exists(name);
  return null;
}

class _BlockPropertiesDialog extends StatefulWidget {
  const _BlockPropertiesDialog({required this.document, required this.block});

  final CadDocument document;
  final BlockRecord block;

  @override
  State<_BlockPropertiesDialog> createState() => _BlockPropertiesDialogState();
}

class _BlockPropertiesDialogState extends State<_BlockPropertiesDialog> {
  late final TextEditingController _name;
  late final TextEditingController _description;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.block.name);
    _description = TextEditingController(text: widget.block.description);
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  void _submit() {
    final trimmed = _name.text.trim();
    final l10n = context.l10n;
    final error = _blockNameError(
      l10n,
      widget.document,
      trimmed,
      current: widget.block.name,
    );
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    final values = (name: trimmed, description: _description.text.trim());
    Navigator.of(context).pop(values);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return FanCadFormWindow(
      name: 'block-info-dialog',
      title: l10n.block_info,
      initialSize: const Size(480, 260),
      minSize: const Size(380, 220),
      maxSize: const Size(620, 380),
      footer: FanCadFormFooter(
        cancelKey: const Key('block-info-cancel'),
        actionKey: const Key('block-info-save'),
        actionLabel: l10n.save,
        onCancel: () => Navigator.of(context).pop(),
        onAction: _submit,
        error: _error,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(FanCadTokens.space4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SettingsLabeledRow(
              label: l10n.block_name,
              child: SettingsTextField(
                key: const Key('block-info-name'),
                controller: _name,
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
              ),
            ),
            const SizedBox(height: FanCadTokens.space2),
            SettingsLabeledRow(
              label: l10n.block_description,
              child: SettingsTextField(
                key: const Key('block-info-description'),
                controller: _description,
                hintText: l10n.block_description_optional,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
