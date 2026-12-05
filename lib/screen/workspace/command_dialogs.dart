import 'package:fancad_core/fancad_core.dart';
import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../services/workspace.dart';
import '../widgets/tokens.dart';
import '../widgets/widgets.dart';

/// One item in a [showCommandChoiceDialog].
class CommandChoice<T> {
  const CommandChoice({
    required this.value,
    required this.label,
    this.key,
    this.leading,
  });

  final T value;
  final String label;
  final Key? key;
  final Widget? leading;
}

/// A compact command form list, used where a command needs one named value.
Future<T?> showCommandChoiceDialog<T>(
  BuildContext context, {
  required String title,
  required List<CommandChoice<T>> choices,
  T? selected,
  String? message,
}) {
  final tokens = context.tokens;
  return showDialog<T>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.4),
    builder: (context) => AlertDialog(
      backgroundColor: tokens.surfaceOverlay,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(FanCadTokens.radiusLarge),
        side: BorderSide(color: tokens.borderStrong),
      ),
      title: Text(title, style: tokens.bodyStyle.copyWith(fontSize: 15)),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (message != null) ...[
              Text(message, style: tokens.labelStyle),
              const SizedBox(height: FanCadTokens.space2),
            ],
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 380),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: choices.length,
                  itemExtent: FanCadTokens.rowHeight,
                  itemBuilder: (context, index) {
                    final choice = choices[index];
                    return FanCadRow(
                      key: choice.key,
                      isSelected: choice.value == selected,
                      onTap: () => Navigator.of(context).pop(choice.value),
                      padding: const EdgeInsets.symmetric(
                        horizontal: FanCadTokens.space2,
                      ),
                      child: Row(
                        children: [
                          if (choice.leading != null) ...[
                            SizedBox(width: 18, child: choice.leading),
                            const SizedBox(width: FanCadTokens.space2),
                          ],
                          Expanded(
                            child: Text(
                              choice.label,
                              style: tokens.bodyStyle,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (choice.value == selected)
                            Icon(
                              Icons.check,
                              size: FanCadTokens.iconSmall,
                              color: tokens.accent,
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const Key('command-choice-cancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l10n.cancel, style: tokens.bodyStyle),
        ),
      ],
    ),
  );
}

/// Values collected by the rectangular array form.
class ArrayCommandValues {
  const ArrayCommandValues({
    required this.columns,
    required this.rows,
    required this.columnSpacing,
    required this.rowSpacing,
  });

  final int columns;
  final int rows;
  final double columnSpacing;
  final double rowSpacing;
}

Future<ArrayCommandValues?> showArrayDialog(
  BuildContext context, {
  required String title,
}) {
  final tokens = context.tokens;
  return showFanCadFormWindow<ArrayCommandValues>(
    context: context,
    builder: (_) => _ArrayDialog(title: title, tokens: tokens),
  );
}

class _ArrayDialog extends StatefulWidget {
  const _ArrayDialog({required this.title, required this.tokens});

  final String title;
  final FanCadTokens tokens;

  @override
  State<_ArrayDialog> createState() => _ArrayDialogState();
}

class _ArrayDialogState extends State<_ArrayDialog> {
  late final List<TextEditingController> _controllers = [
    TextEditingController(text: '3'),
    TextEditingController(text: '3'),
    TextEditingController(text: '10'),
    TextEditingController(text: '10'),
  ];
  late final FocusNode _firstFocus = FocusNode(debugLabel: 'array-columns');
  var _valid = true;
  var _repeats = true;

  @override
  void initState() {
    super.initState();
    for (final controller in _controllers) {
      controller.addListener(_validate);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _firstFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    _firstFocus.dispose();
    super.dispose();
  }

  ArrayCommandValues? get _values {
    final columns = int.tryParse(_controllers[0].text.trim());
    final rows = int.tryParse(_controllers[1].text.trim());
    final columnSpacing = double.tryParse(_controllers[2].text.trim());
    final rowSpacing = double.tryParse(_controllers[3].text.trim());
    if (columns == null ||
        rows == null ||
        columnSpacing == null ||
        rowSpacing == null ||
        columns < 1 ||
        rows < 1 ||
        !columnSpacing.isFinite ||
        !rowSpacing.isFinite) {
      return null;
    }
    return ArrayCommandValues(
      columns: columns,
      rows: rows,
      columnSpacing: columnSpacing,
      rowSpacing: rowSpacing,
    );
  }

  void _validate() {
    final values = _values;
    final valid = values != null;
    final repeats = values != null && values.columns * values.rows > 1;
    if (valid == _valid && repeats == _repeats) return;
    setState(() {
      _valid = valid;
      _repeats = repeats;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final error = !_valid
        ? l10n.array_invalid
        : !_repeats
        ? l10n.array_needs_repeat
        : null;
    return FanCadFormWindow(
      name: 'array-form',
      title: widget.title,
      initialSize: const Size(520, 520),
      minSize: const Size(420, 340),
      maxSize: const Size(620, 620),
      footer: FanCadFormFooter(
        cancelKey: const Key('array-form-cancel'),
        actionKey: const Key('array-form-apply'),
        actionLabel: l10n.apply,
        onCancel: () => Navigator.of(context).pop(),
        onAction: _valid && _repeats
            ? () {
                final values = _values;
                if (values == null) return;
                Navigator.of(context).pop(values);
              }
            : null,
        error: error,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(FanCadTokens.space4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SettingsLabeledRow(
              label: l10n.array_columns,
              child: SettingsTextField(
                key: const Key('array-columns'),
                controller: _controllers[0],
                focusNode: _firstFocus,
                keyboardType: TextInputType.number,
              ),
            ),
            const SizedBox(height: FanCadTokens.space2),
            SettingsLabeledRow(
              label: l10n.array_rows,
              child: SettingsTextField(
                key: const Key('array-rows'),
                controller: _controllers[1],
                keyboardType: TextInputType.number,
              ),
            ),
            const SizedBox(height: FanCadTokens.space2),
            SettingsLabeledRow(
              label: l10n.array_column_spacing,
              child: SettingsTextField(
                key: const Key('array-column-spacing'),
                controller: _controllers[2],
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
              ),
            ),
            const SizedBox(height: FanCadTokens.space2),
            SettingsLabeledRow(
              label: l10n.array_row_spacing,
              child: SettingsTextField(
                key: const Key('array-row-spacing'),
                controller: _controllers[3],
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Default values for every prompt-on-insert attribute.
///
/// The GUI inserts with these so the reference lands before anyone is asked
/// for values; the attribute window opens on the placed reference afterwards.
/// Constant and preset tags keep their definition defaults in the command.
Map<String, String> insertAttributeDefaults(
  CadDocument document,
  String blockName,
) => {
  for (final definition in document.attdefsOf(blockName))
    if (definition.asksOnInsert) definition.tag: definition.defaultValue,
};

Future<void> insertBlockFromGui(
  BuildContext context,
  Workspace workspace,
  String blockName,
) async {
  final tab = workspace.activeDrawing;
  if (tab == null) return;
  final document = tab.document;
  final result = await workspace.run(
    'edit.insert',
    args: {'name': blockName, ...insertAttributeDefaults(document, blockName)},
  );
  if (!result.isOk || !context.mounted) return;
  final ids = [
    for (final id in (result.data?['ids'] as List?) ?? const [])
      if (id is int) id,
  ];
  // A Multiple run leaves every reference with the definition defaults; one
  // window per click would stack forms. Double-click a reference to fill it.
  if (ids.length != 1) return;
  final prompted = document
      .attdefsOf(blockName)
      .any((definition) => definition.asksOnInsert);
  if (!prompted || workspace.activeDrawing?.session.id != tab.session.id) {
    return;
  }
  workspace.requestAttributeEdit(ids.single);
}
