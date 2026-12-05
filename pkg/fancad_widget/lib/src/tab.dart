import 'package:flutter/material.dart';

import 'focusable.dart';
import 'tokens.dart';

/// How a [FanCadTab] paints its selected and hover chrome.
enum FanCadTabStyle {
  /// Document and assistant session tabs: quiet fill, bottom accent.
  strip,

  /// A full-width list row, as used for layout names.
  row,

  /// Settings navigation: accent ink and a 2px underline.
  underline,
}

/// Shared hover and selected chrome for a tab or nav item.
///
/// The parent still owns the label, close button and leftover keys.
class FanCadTab extends StatelessWidget {
  const FanCadTab({
    super.key,
    required this.selected,
    required this.onTap,
    required this.child,
    this.style = FanCadTabStyle.strip,
    this.height,
    this.padding,
    this.constraints,
    this.tooltip,
    this.onClose,
    this.onDoubleTap,
    this.onSecondaryTap,
    this.onSecondaryTapDown,
    this.onHoverChanged,
    this.focusable = false,
  });

  final bool selected;
  final VoidCallback onTap;
  final Widget child;
  final FanCadTabStyle style;
  final double? height;
  final EdgeInsetsGeometry? padding;
  final BoxConstraints? constraints;
  final String? tooltip;
  final VoidCallback? onClose;
  final VoidCallback? onDoubleTap;
  final VoidCallback? onSecondaryTap;
  final void Function(Offset globalPosition)? onSecondaryTapDown;
  final ValueChanged<bool>? onHoverChanged;

  /// Whether Tab can reach this tab and Enter activates it.
  final bool focusable;

  @override
  Widget build(BuildContext context) {
    Widget tab = FanCadFocusable(
      focusable: focusable,
      mouseCursor: SystemMouseCursors.click,
      onActivate: focusable ? onTap : null,
      onHoverChanged: onHoverChanged,
      debugLabel: 'fan-cad-tab',
      builder: (context, hovered, focused) {
        final tokens = context.tokens;
        final idle = hovered ? tokens.hover : Colors.transparent;

        late final Widget painted;
        switch (style) {
          case FanCadTabStyle.strip:
            painted = Container(
              constraints: constraints,
              height: height,
              padding:
                  padding ??
                  const EdgeInsets.only(
                    left: FanCadTokens.space3,
                    right: FanCadTokens.space1,
                  ),
              decoration: BoxDecoration(
                color: selected ? tokens.pressed : idle,
                border: Border(
                  right: BorderSide(color: tokens.border),
                  bottom: BorderSide(
                    color: selected ? tokens.accent : Colors.transparent,
                  ),
                ),
              ),
              child: child,
            );
          case FanCadTabStyle.row:
            painted = Container(
              constraints: constraints,
              height: height ?? FanCadTokens.tabBarHeight,
              padding:
                  padding ??
                  const EdgeInsets.symmetric(horizontal: FanCadTokens.space3),
              color: selected ? tokens.selection : idle,
              child: child,
            );
          case FanCadTabStyle.underline:
            painted = Padding(
              padding:
                  padding ?? const EdgeInsets.only(top: FanCadTokens.space1),
              child: IntrinsicWidth(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    child,
                    const SizedBox(height: 6),
                    ColoredBox(
                      color: selected ? tokens.accent : Colors.transparent,
                      child: const SizedBox(height: 2),
                    ),
                  ],
                ),
              ),
            );
        }

        Widget tab = GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          onDoubleTap: onDoubleTap,
          onTertiaryTapUp: onClose == null ? null : (_) => onClose!(),
          onSecondaryTap: onSecondaryTap,
          onSecondaryTapDown: onSecondaryTapDown == null
              ? null
              : (details) => onSecondaryTapDown!(details.globalPosition),
          child: painted,
        );
        if (focused) {
          tab = Container(
            decoration: BoxDecoration(
              border: Border.all(color: tokens.focusRing, width: 2),
            ),
            child: tab,
          );
        }
        return tab;
      },
    );
    final tooltip = this.tooltip;
    if (tooltip != null && tooltip.isNotEmpty) {
      tab = Tooltip(message: tooltip, child: tab);
    }
    return tab;
  }
}
