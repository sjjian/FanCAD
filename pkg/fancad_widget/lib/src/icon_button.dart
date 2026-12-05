import 'package:flutter/material.dart';

import 'focusable.dart';
import 'tokens.dart';

/// A flat square icon button, as used in the activity bar and tab strip.
class FanCadIconButton extends StatelessWidget {
  const FanCadIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.isActive = false,
    this.size = 28,
    this.iconSize = FanCadTokens.iconMedium,
    this.visualSize,
    this.showActiveBar = false,
    this.enabled = true,
    this.destructive = false,
    this.focusNode,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final FocusNode? focusNode;
  final bool isActive;
  final double size;
  final double iconSize;

  /// The drawn hover/focus surface. Defaults to [size]; the hit area stays
  /// [size], so a smaller visual box can sit inside a denser row.
  final double? visualSize;

  /// Activity-bar item: a quiet rounded chip instead of an accent rail.
  final bool showActiveBar;
  final bool enabled;

  /// Window-close and similar actions: hover tints the icon with [FanCadTokens.danger].
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final enabled = this.enabled && onPressed != null;
    final visualSize = this.visualSize ?? size;
    Widget button = FanCadFocusable(
      focusNode: focusNode,
      focusable: enabled,
      trackHover: enabled,
      mouseCursor: enabled
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onActivate: enabled ? onPressed : null,
      debugLabel: 'fan-cad-icon-button',
      builder: (context, hovered, focused) {
        final tokens = context.tokens;
        final color = !enabled
            ? tokens.disabled
            : destructive && hovered
            ? tokens.danger
            : isActive
            ? tokens.text
            : tokens.textMuted;
        final fill = !enabled
            ? Colors.transparent
            : destructive && hovered
            ? tokens.danger.withValues(alpha: tokens.isDark ? 0.16 : 0.12)
            : isActive && showActiveBar
            ? tokens.pressed
            : hovered
            ? tokens.hover
            : Colors.transparent;
        return GestureDetector(
          onTap: enabled ? onPressed : null,
          child: SizedBox(
            width: size,
            height: size,
            child: Center(
              child: Container(
                width: visualSize,
                height: visualSize,
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: BorderRadius.circular(
                    showActiveBar
                        ? FanCadTokens.radius
                        : FanCadTokens.radiusSmall,
                  ),
                  border: focused
                      ? Border.all(color: tokens.focusRing, width: 2)
                      : null,
                ),
                child: Center(
                  child: Icon(icon, size: iconSize, color: color),
                ),
              ),
            ),
          ),
        );
      },
    );

    final tooltip = this.tooltip;
    if (tooltip != null && tooltip.isNotEmpty) {
      button = Tooltip(
        message: tooltip,
        waitDuration: const Duration(milliseconds: 500),
        child: button,
      );
    }
    return button;
  }
}
