import 'package:flutter/material.dart';

import '../widgets/tokens.dart';
import '../widgets/widgets.dart';

/// The floating card at the top of the canvas.
///
/// The guide carries the command name, the current action, how to answer, and
/// the option buttons. It never carries the input field, Enter, Cancel or a
/// validation error: those belong to the command hub.
class CommandGuideHud extends StatelessWidget {
  const CommandGuideHud({
    super.key,
    required this.title,
    required this.action,
    required this.guidance,
    required this.options,
    required this.onOption,
  });

  final String? title;
  final String action;
  final String? guidance;
  final List<String> options;
  final ValueChanged<String> onOption;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return CanvasTopCard(
      cardKey: const Key('canvas-prompt-hud'),
      borderColor: tokens.borderStrong,
      child: Row(
        children: [
          Icon(
            Icons.edit_outlined,
            size: FanCadTokens.iconMedium,
            color: tokens.accent,
          ),
          const SizedBox(width: FanCadTokens.space2),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (title != null) ...[
                      Text(
                        title!,
                        style: tokens.labelStyle.copyWith(
                          color: tokens.accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: FanCadTokens.space2),
                    ],
                    Expanded(
                      child: Text(
                        action,
                        style: tokens.bodyStyle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                if (guidance != null && guidance!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Text(
                      guidance!,
                      style: tokens.bodyStyle.copyWith(
                        color: tokens.textMuted,
                        fontSize: 11,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
          ),
          for (final option in options)
            Padding(
              padding: const EdgeInsets.only(left: FanCadTokens.space1),
              child: PromptKeywordChip(
                label: option,
                onPressed: () => onOption(option),
              ),
            ),
        ],
      ),
    );
  }
}

/// The floating card used by the guide, export status and bbox pickers.
class CanvasTopCard extends StatelessWidget {
  const CanvasTopCard({
    super.key,
    required this.cardKey,
    required this.borderColor,
    required this.child,
  });

  /// On the card itself, so a test measures the strip and not the full align.
  final Key cardKey;
  final Color borderColor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.only(top: FanCadTokens.space3),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Material(
            color: tokens.surfaceOverlay,
            elevation: 8,
            shadowColor: Colors.black.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(FanCadTokens.radius),
            child: Container(
              key: cardKey,
              padding: const EdgeInsets.symmetric(
                horizontal: FanCadTokens.space3,
                vertical: FanCadTokens.space2,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(FanCadTokens.radius),
                border: Border.all(color: borderColor),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
