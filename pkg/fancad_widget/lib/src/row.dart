import 'package:flutter/material.dart';

import 'focusable.dart';
import 'tokens.dart';

/// A dense selectable row, the building block of every panel list.
class FanCadRow extends StatelessWidget {
  const FanCadRow({
    super.key,
    required this.child,
    this.onTap,
    this.onDoubleTap,
    this.onSecondaryTap,
    this.isSelected = false,
    this.height = FanCadTokens.rowHeight,
    this.padding = const EdgeInsets.symmetric(horizontal: FanCadTokens.space2),
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onDoubleTap;
  final VoidCallback? onSecondaryTap;
  final bool isSelected;
  final double height;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final tappable = onTap != null;
    return FanCadFocusable(
      focusable: tappable,
      trackHover: tappable,
      mouseCursor: tappable
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onActivate: onTap,
      debugLabel: 'fan-cad-row',
      builder: (context, hovered, focused) {
        final tokens = context.tokens;
        return GestureDetector(
          onTap: onTap,
          onDoubleTap: onDoubleTap,
          onSecondaryTap: onSecondaryTap,
          child: Container(
            height: height,
            padding: padding,
            decoration: BoxDecoration(
              color: isSelected
                  ? tokens.selection
                  : hovered
                  ? tokens.hover
                  : Colors.transparent,
              border: focused
                  ? Border.all(color: tokens.focusRing, width: 2)
                  : null,
            ),
            alignment: Alignment.centerLeft,
            child: child,
          ),
        );
      },
    );
  }
}
