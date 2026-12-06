import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../models/command_line.dart';
import '../widgets/tokens.dart';
import '../widgets/widgets.dart';

/// The command input at the bottom of the window.
///
/// It owns only what belongs to the answer: the field, its placeholder,
/// candidates and count, the inline error, Enter and Cancel. The command name,
/// the current action, guidance and option buttons live in the guide HUD above
/// the canvas.
class CommandHub extends StatelessWidget {
  const CommandHub({
    super.key,
    required this.input,
    required this.focusNode,
    required this.searching,
    required this.awaiting,
    required this.running,
    required this.placeholder,
    required this.error,
    required this.canAccept,
    required this.onSubmitted,
    required this.onAccept,
    required this.onCancel,
    required this.onToggleMode,
    this.fieldLink,
    this.trailing,
  });

  final TextEditingController input;
  final FocusNode focusNode;
  final bool searching;
  final bool awaiting;
  final bool running;

  /// Parameter and type, for example "Specify center point · click or type".
  final String placeholder;

  /// Inline validation error. Never part of the field text.
  final String? error;

  final bool canAccept;

  final ValueChanged<String> onSubmitted;
  final VoidCallback onAccept;
  final VoidCallback onCancel;
  final VoidCallback onToggleMode;

  /// Search match controls, shown only while the field is searching text.
  final Widget? trailing;

  /// Leader on the field itself. The candidate list follows it so it can sit
  /// flush with the field instead of the whole command bar.
  final LayerLink? fieldLink;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final l10n = context.l10n;
    return Container(
      height: CommandLineLayout.commandLineHeight,
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: awaiting ? tokens.accent : Colors.transparent,
            width: awaiting ? 2 : 1,
          ),
        ),
      ),
      child: Row(
        children: [
          Tooltip(
            message: searching ? l10n.hud_mode_search : l10n.hud_mode_command,
            waitDuration: const Duration(milliseconds: 500),
            child: SizedBox(
              key: const Key('canvas-hud-mode'),
              width: 24,
              height: 24,
              child: Icon(
                searching ? Icons.search : Icons.terminal_outlined,
                size: FanCadTokens.iconMedium,
                // A command owns the field: light the mode icon so the bar
                // reads as busy rather than merely idle.
                color: awaiting || running ? tokens.accent : tokens.textMuted,
              ),
            ),
          ),
          const SizedBox(width: FanCadTokens.space1),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: _FieldAnchor(
                    link: fieldLink,
                    child: Focus(
                      canRequestFocus: false,
                      skipTraversal: true,
                      child: FanCadTextField(
                        controller: input,
                        focusNode: focusNode,
                        hintText: searching
                            ? l10n.hint_search_text
                            : awaiting
                            ? placeholder
                            : l10n.hint_type_command,
                        onSubmitted: onSubmitted,
                      ),
                    ),
                  ),
                ),
                if (error != null)
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.only(left: FanCadTokens.space2),
                      child: Text(
                        error!,
                        key: const Key('command-input-error'),
                        style: tokens.bodyStyle.copyWith(color: tokens.danger),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (awaiting || running)
            Flexible(
              child: Align(
                alignment: Alignment.centerRight,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (canAccept)
                        Padding(
                          padding: const EdgeInsets.only(
                            left: FanCadTokens.space1,
                          ),
                          child: FanCadIconButton(
                            key: const Key('command-prompt-accept'),
                            icon: Icons.check,
                            tooltip: l10n.accept,
                            isActive: true,
                            size: 24,
                            iconSize: FanCadTokens.iconMedium,
                            onPressed: onAccept,
                          ),
                        ),
                      if (awaiting || running)
                        Padding(
                          padding: const EdgeInsets.only(
                            left: FanCadTokens.space1,
                          ),
                          child: FanCadIconButton(
                            key: const Key('command-prompt-cancel'),
                            icon: Icons.close,
                            tooltip: l10n.cancel,
                            size: 24,
                            iconSize: FanCadTokens.iconMedium,
                            onPressed: onCancel,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ?trailing,
          // Idle: switch to search. Searching: switch back. While a command is
          // running or waiting the field belongs to it, so the switch would
          // only stack search results over the prompt and is hidden.
          if (searching || (!awaiting && !running))
            FanCadIconButton(
              key: const Key('canvas-hud-mode-switch'),
              icon: Icons.swap_horiz,
              tooltip: searching
                  ? l10n.hud_switch_to_command
                  : l10n.hud_switch_to_search,
              size: 24,
              iconSize: FanCadTokens.iconMedium,
              onPressed: onToggleMode,
            ),
        ],
      ),
    );
  }
}

/// Marks the field as a [LayerLink] leader when the hub is shown with a
/// floating candidate list. Without a link the child is returned untouched so
/// standalone panes keep their current tree.
class _FieldAnchor extends StatelessWidget {
  const _FieldAnchor({required this.link, required this.child});

  final LayerLink? link;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final link = this.link;
    if (link == null) return child;
    return CompositedTransformTarget(link: link, child: child);
  }
}
