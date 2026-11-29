import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../models/fonts.dart';
import '../widgets/tokens.dart';
import '../widgets/widgets.dart';

/// Prompts the user to select a discovered CAD font folder that matches
/// missing SHX fonts in the active drawing.
///
/// Lives on the canvas side because the prompt is raised by opening a drawing,
/// not by the settings page, and it only needs the folder list to choose from.
Future<String?> showShxFontPromptDialog(
  BuildContext context, {
  required ShxFontPromptModel prompt,
}) {
  return showDialog<String>(
    context: context,
    barrierDismissible: true,
    barrierColor: Colors.black.withValues(alpha: 0.4),
    builder: (context) => _ShxFontPromptDialog(prompt: prompt),
  );
}

class _ShxFontPromptDialog extends StatefulWidget {
  const _ShxFontPromptDialog({required this.prompt});

  final ShxFontPromptModel prompt;

  @override
  State<_ShxFontPromptDialog> createState() => _ShxFontPromptDialogState();
}

class _ShxFontPromptDialogState extends State<_ShxFontPromptDialog> {
  late String _selectedPath = widget.prompt.candidates.first.path;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final l10n = context.l10n;
    final missingText = widget.prompt.missingFonts.take(5).join(', ');

    void close([String? selected]) => Navigator.of(context).pop(selected);

    return Dialog(
      key: const Key('shx-font-prompt-dialog'),
      backgroundColor: tokens.surfaceOverlay,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(FanCadTokens.radiusLarge),
        side: BorderSide(color: tokens.borderStrong),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460, maxHeight: 480),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            FanCadTokens.space4,
            FanCadTokens.space3,
            FanCadTokens.space4,
            FanCadTokens.space3,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.settings_fonts_prompt_title,
                      style: tokens.dialogTitleStyle,
                    ),
                  ),
                  FanCadIconButton(
                    icon: Icons.close,
                    tooltip: l10n.close,
                    iconSize: FanCadTokens.iconSmall,
                    onPressed: close,
                  ),
                ],
              ),
              const SizedBox(height: FanCadTokens.space2),
              Text(
                l10n.settings_fonts_prompt_body(missingText),
                style: tokens.bodyStyle,
              ),
              const SizedBox(height: FanCadTokens.space3),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 240),
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      for (
                        var i = 0;
                        i < widget.prompt.candidates.length;
                        i++
                      ) ...[
                        if (i > 0) const SizedBox(height: FanCadTokens.space2),
                        _PromptCandidateTile(
                          candidate: widget.prompt.candidates[i],
                          selected:
                              widget.prompt.candidates[i].path == _selectedPath,
                          onSelect: () => setState(
                            () => _selectedPath =
                                widget.prompt.candidates[i].path,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: FanCadTokens.space3),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  SettingsSecondaryButton(
                    key: const Key('shx-font-prompt-skip'),
                    label: l10n.settings_fonts_prompt_skip,
                    onPressed: close,
                  ),
                  const SizedBox(width: FanCadTokens.space2),
                  SettingsPrimaryButton(
                    key: const Key('shx-font-prompt-confirm'),
                    label: l10n.settings_fonts_prompt_import,
                    onPressed: () => close(_selectedPath),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PromptCandidateTile extends StatelessWidget {
  const _PromptCandidateTile({
    required this.candidate,
    required this.selected,
    required this.onSelect,
  });

  final ShxFontCandidateMatchModel candidate;
  final bool selected;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final l10n = context.l10n;
    final matched = candidate.matchedFonts.take(4).join(', ');
    return GestureDetector(
      onTap: onSelect,
      behavior: HitTestBehavior.opaque,
      child: Container(
        key: Key('shx-font-prompt-candidate-${candidate.path}'),
        padding: const EdgeInsets.symmetric(
          horizontal: FanCadTokens.space3,
          vertical: FanCadTokens.space2,
        ),
        decoration: BoxDecoration(
          color: tokens.surfaceRaised,
          borderRadius: BorderRadius.circular(FanCadTokens.radius),
          border: Border.all(
            color: selected ? tokens.accent : tokens.borderStrong,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              size: FanCadTokens.iconMedium,
              color: selected ? tokens.accent : tokens.textMuted,
            ),
            const SizedBox(width: FanCadTokens.space2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    shxFontFolderName(candidate.path),
                    style: tokens.bodyStyle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    shxFontShortPath(candidate.path),
                    style: tokens.labelStyle.copyWith(color: tokens.textMuted),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    l10n.settings_fonts_prompt_matched(matched),
                    style: tokens.labelStyle.copyWith(color: tokens.accent),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
