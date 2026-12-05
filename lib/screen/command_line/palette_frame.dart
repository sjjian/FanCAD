import 'package:flutter/material.dart';

import '../widgets/tokens.dart';

/// The dimmed backdrop and floating panel shared by the palettes.
///
/// A dismiss layer rather than a modal route, so the canvas underneath stays
/// live and nothing ever blocks a running command.
class PaletteFrame extends StatelessWidget {
  const PaletteFrame({super.key, required this.onDismiss, required this.child});

  final VoidCallback onDismiss;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: onDismiss,
            child: ColoredBox(color: Colors.black.withValues(alpha: 0.35)),
          ),
        ),
        Positioned(
          top: 72,
          left: 0,
          right: 0,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Container(
                decoration: BoxDecoration(
                  color: tokens.surfaceOverlay,
                  borderRadius: BorderRadius.circular(FanCadTokens.radiusLarge),
                  border: Border.all(color: tokens.borderStrong),
                  boxShadow: [
                    BoxShadow(
                      color: tokens.shadow,
                      blurRadius: 20,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: child,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
