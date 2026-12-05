import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/l10n.dart';
import 'row.dart';
import 'tokens.dart';

/// The header above a panel's contents.
class PanelHeader extends StatelessWidget {
  const PanelHeader({super.key, required this.title, this.actions = const []});

  final String title;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Container(
      height: FanCadTokens.tabBarHeight,
      padding: const EdgeInsets.only(
        left: FanCadTokens.space3,
        right: FanCadTokens.space1,
      ),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: tokens.borderMuted)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: tokens.sectionTitleStyle,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

/// A labelled section inside a panel.
class PanelSection extends StatelessWidget {
  const PanelSection({
    super.key,
    required this.title,
    required this.children,
    this.trailing,
  });

  final String title;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(
            left: FanCadTokens.space3,
            right: FanCadTokens.space2,
            top: FanCadTokens.space3,
            bottom: FanCadTokens.space1,
          ),
          child: Row(
            children: [
              Expanded(child: Text(title, style: tokens.sectionTitleStyle)),
              ?trailing,
            ],
          ),
        ),
        ...children,
      ],
    );
  }
}

/// A name and value on one line, as the properties panel uses.
class PropertyRow extends StatelessWidget {
  const PropertyRow({
    super.key,
    required this.label,
    required this.value,
    this.onTap,
    this.isEditable = false,
    this.locked = false,
    this.copyText,
    this.onCopied,
    this.trailing,
  });

  final String label;
  final Widget value;
  final VoidCallback? onTap;
  final bool isEditable;

  /// An editable property that the drawing currently refuses to change, such
  /// as an object on a locked layer. The row stays readable and copyable but
  /// loses its edit affordance and shows a lock instead.
  final bool locked;

  /// Copied on right-click, or on a left-click when the row is not editable.
  final String? copyText;
  final ValueChanged<String>? onCopied;

  /// Sits after the value, outside the row tap, so its own press is not a copy.
  ///
  /// Laid out in the same column as the edit chevron: an 18px slot, then
  /// [FanCadTokens.space1] before the panel edge.
  final Widget? trailing;

  /// Width of the label column, before the row's left padding.
  static const double labelWidth = 104;

  /// Width of the column shared by the chevron and [trailing].
  static const double accessorySlot = 18;

  void _copy(BuildContext context) {
    final text = copyText;
    if (text == null || text.isEmpty) return;
    Clipboard.setData(ClipboardData(text: text));
    onCopied?.call(text);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final tooltip = locked
        ? context.l10n.layer_locked_hint
        : onTap != null
        ? context.l10n.click_to_change(label)
        : copyText != null
        ? context.l10n.click_to_copy_label(label)
        : null;
    final Widget row = FanCadRow(
      onTap: locked
          ? null
          : (onTap ?? (copyText == null ? null : () => _copy(context))),
      onSecondaryTap: copyText == null ? null : () => _copy(context),
      height: FanCadTokens.rowHeight,
      padding: EdgeInsets.only(
        left: FanCadTokens.space3,
        right: trailing == null ? FanCadTokens.space1 : 0,
      ),
      child: Row(
        children: [
          SizedBox(
            width: labelWidth,
            child: Text(
              label,
              style: tokens.labelStyle,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Expanded(
            child: DefaultTextStyle(
              style: tokens.monoStyle.copyWith(
                color: isEditable && !locked ? tokens.text : tokens.textMuted,
              ),
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              child: value,
            ),
          ),
          if (isEditable && !locked)
            SizedBox(
              width: accessorySlot,
              child: Center(
                child: Icon(
                  Icons.chevron_right,
                  size: FanCadTokens.iconSmall,
                  color: tokens.textFaint,
                ),
              ),
            )
          else if (locked)
            SizedBox(
              width: accessorySlot,
              child: Center(
                child: Icon(
                  Icons.lock_outline,
                  size: FanCadTokens.iconSmall,
                  color: tokens.textFaint,
                ),
              ),
            ),
        ],
      ),
    );
    final labeled = tooltip == null
        ? row
        : Tooltip(
            message: tooltip,
            waitDuration: const Duration(milliseconds: 600),
            child: row,
          );
    final extra = trailing;
    if (extra == null) return labeled;
    return Row(
      children: [
        Expanded(child: labeled),
        Padding(
          padding: const EdgeInsets.only(right: FanCadTokens.space1),
          child: SizedBox(
            width: accessorySlot,
            height: FanCadTokens.rowHeight,
            child: Center(child: extra),
          ),
        ),
      ],
    );
  }
}
