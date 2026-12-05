import 'package:flutter/material.dart';

import 'focusable.dart';
import 'tokens.dart';

/// A panel-centered empty state: a large muted glyph, a short line of copy,
/// and an optional action. The icon keeps an empty panel from looking like a
/// rendering failure.
class FanCadEmpty extends StatelessWidget {
  const FanCadEmpty({
    super.key,
    required this.message,
    this.detail,
    this.actionLabel,
    this.onAction,
    this.icon = Icons.inbox_outlined,
  });

  final String message;
  final String? detail;
  final String? actionLabel;
  final VoidCallback? onAction;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(FanCadTokens.space4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 40, color: tokens.textFaint),
              const SizedBox(height: FanCadTokens.space3),
            ],
            Text(
              message,
              style: tokens.bodyStyle.copyWith(color: tokens.textMuted),
              textAlign: TextAlign.center,
            ),
            if (detail != null) ...[
              const SizedBox(height: FanCadTokens.space2),
              Text(
                detail!,
                style: tokens.labelStyle.copyWith(color: tokens.textFaint),
                textAlign: TextAlign.center,
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: FanCadTokens.space3),
              _EmptyAction(label: actionLabel!, onPressed: onAction!),
            ],
          ],
        ),
      ),
    );
  }
}

/// Shrink-wrapped so a short label stays under the centered copy instead of
/// stretching into a left-aligned list row.
class _EmptyAction extends StatelessWidget {
  const _EmptyAction({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FanCadFocusable(
      onActivate: onPressed,
      mouseCursor: SystemMouseCursors.click,
      debugLabel: 'empty-action',
      builder: (context, hovered, focused) {
        final tokens = context.tokens;
        return GestureDetector(
          onTap: onPressed,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: hovered ? tokens.hover : Colors.transparent,
              borderRadius: BorderRadius.circular(FanCadTokens.radiusSmall),
              border: focused
                  ? Border.all(color: tokens.focusRing, width: 2)
                  : null,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: FanCadTokens.space2,
                vertical: FanCadTokens.space1,
              ),
              child: Text(
                label,
                style: tokens.bodyStyle.copyWith(color: tokens.accent),
              ),
            ),
          ),
        );
      },
    );
  }
}
