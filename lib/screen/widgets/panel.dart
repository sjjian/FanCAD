import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/l10n.dart';
import 'icon_button.dart';
import 'row.dart';
import 'tokens.dart';

/// The header above a panel's contents.
class PanelHeader extends StatelessWidget {
  const PanelHeader({super.key, required this.title, this.actions = const []});

  final String title;
  final List<Widget> actions;

  /// The shared hit area and glyph size for a panel-header icon action.
  static const double actionSize = 24;
  static const double actionIconSize = FanCadTokens.iconMedium;

  /// A slightly smaller glyph for actions whose shape fills the icon box,
  /// such as the eye, pencil, copy, clear and folder.
  static const double compactActionIconSize = 14;

  /// The gap between the panel edge and a trailing action.
  ///
  /// Header actions, row "more" buttons, filter clears and property-row
  /// accessories all use this inset and [actionSize], so their glyphs share
  /// one right-hand column.
  static const double actionInset = FanCadTokens.space2;

  /// The drawn surface of a row action. The 24px hit area still aligns with
  /// header actions, but the visible box keeps clear of the 26px row edge.
  static const double rowActionSize = 20;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Container(
      height: FanCadTokens.tabBarHeight,
      padding: const EdgeInsets.only(
        left: FanCadTokens.space3,
        right: actionInset,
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
  });

  final String label;
  final Widget value;
  final VoidCallback? onTap;
  final bool isEditable;

  /// An editable property that the drawing currently refuses to change, such
  /// as an object on a locked layer. The row stays readable and copyable but
  /// loses its edit affordance and shows a lock instead.
  final bool locked;

  /// Copied on a left-click when the row is not editable.
  final String? copyText;
  final ValueChanged<String>? onCopied;

  /// Width of the label column, before the row's left padding.
  static const double labelWidth = 104;

  void _copy(BuildContext context) {
    final text = copyText;
    if (text == null || text.isEmpty) return;
    Clipboard.setData(ClipboardData(text: text));
    onCopied?.call(text);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final tooltip = locked && onTap != null
        ? context.l10n.layer_locked_hint
        : onTap != null
        ? context.l10n.click_to_change(label)
        : copyText != null
        ? context.l10n.click_to_copy_label(label)
        : null;
    final copy = copyText == null ? null : () => _copy(context);
    final accessory = isEditable && !locked
        ? Icons.chevron_right
        : locked
        ? Icons.lock_outline
        : null;
    final Widget row = FanCadRow(
      onTap: locked && onTap != null ? null : (onTap ?? copy),
      height: FanCadTokens.rowHeight,
      padding: const EdgeInsets.only(
        left: FanCadTokens.space3,
        right: PanelHeader.actionInset,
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
          if (accessory != null)
            FanCadIconButton(
              icon: accessory,
              onPressed: null,
              enabled: false,
              size: PanelHeader.actionSize,
              visualSize: PanelHeader.rowActionSize,
              iconSize: FanCadTokens.iconSmall,
            ),
        ],
      ),
    );
    if (tooltip == null) return row;
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 600),
      child: row,
    );
  }
}
