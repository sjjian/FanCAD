import 'package:fancad_command/fancad_command.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n.dart';
import '../../services/command/input_state.dart';
import '../../services/command_line.dart';
import '../../services/workspace.dart';
import '../widgets/tokens.dart';

/// The existing-name list above the command hub.
///
/// It reads the active [InputState], so typing, arrow keys and Escape all
/// change one source of truth. A pick hands the value back through the normal
/// command-line submit path instead of bypassing it.
class CommandCandidates extends ConsumerWidget {
  const CommandCandidates({
    super.key,
    required this.workspace,
    required this.onPick,
  });

  final Workspace workspace;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A new prompt changes the active session's state object, so rebuild with
    // the prompt rather than only when the field text changes.
    ref.watch(commandLineNotifierProvider.select((model) => model.prompt));
    final activeId = ref.watch(
      workspaceNotifierProvider.select((state) => state.activeSessionId),
    );
    // A new command installs a new InputState even when its first prompt reads
    // exactly like the previous command's last one. Listening to the runtime
    // makes this widget reattach to the state that is actually live.
    return ListenableBuilder(
      listenable: workspace.commandRuntime,
      builder: (context, _) {
        final state = activeId == null
            ? null
            : workspace.inputStateFor(activeId);
        if (state == null) return const SizedBox.shrink();
        final tab = workspace.active;
        final search = tab != null && !tab.isStartPage && !tab.isOpeningShell
            ? tab.textSearch
            : null;
        return ListenableBuilder(
          listenable: search == null
              ? state
              : Listenable.merge([state, search]),
          builder: (context, _) =>
              _buildList(context, state, searching: search?.open == true),
        );
      },
    );
  }

  Widget _buildList(
    BuildContext context,
    InputState state, {
    required bool searching,
  }) {
    // Search mode uses the same field for drawn text. A command's candidate
    // list must not sit on top of those results.
    if (searching || !state.candidatesOpen) return const SizedBox.shrink();
    final tokens = context.tokens;
    final l10n = context.l10n;
    final empty = state.candidates.isEmpty;
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(
          left: 32,
          right: FanCadTokens.space2,
          bottom: 4,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Material(
            color: tokens.surfaceOverlay,
            elevation: 8,
            shadowColor: Colors.black.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(FanCadTokens.radius),
            child: Container(
              key: const Key('command-candidates'),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(FanCadTokens.radius),
                border: Border.all(color: tokens.borderStrong),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxHeight: FanCadTokens.rowHeight * 8,
                ),
                child: empty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: FanCadTokens.space2,
                          vertical: FanCadTokens.space2,
                        ),
                        child: Text(
                          state.emptyLabel ?? l10n.candidate_no_match,
                          key: const Key('command-candidates-empty'),
                          style: tokens.bodyStyle.copyWith(
                            color: tokens.textMuted,
                          ),
                        ),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        itemCount: state.candidates.length,
                        itemBuilder: (context, index) {
                          final candidate = state.candidates[index];
                          return _CandidateRow(
                            candidate: candidate,
                            highlighted: index == state.highlighted,
                            onTap: () => onPick(candidate.value),
                          );
                        },
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CandidateRow extends StatelessWidget {
  const _CandidateRow({
    required this.candidate,
    required this.highlighted,
    required this.onTap,
  });

  final InputCandidate candidate;
  final bool highlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final l10n = context.l10n;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Container(
          key: Key('command-candidate-${candidate.value}'),
          height: FanCadTokens.rowHeight,
          padding: const EdgeInsets.symmetric(horizontal: FanCadTokens.space2),
          color: highlighted ? tokens.selection : Colors.transparent,
          child: Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        candidate.label,
                        style: tokens.bodyStyle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (candidate.detail case final detail?)
                      Padding(
                        padding: const EdgeInsets.only(
                          left: FanCadTokens.space2,
                        ),
                        child: Text(
                          detail,
                          style: tokens.labelStyle.copyWith(
                            color: tokens.textMuted,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                ),
              ),
              if (candidate.current)
                Padding(
                  padding: const EdgeInsets.only(left: FanCadTokens.space2),
                  child: Text(
                    l10n.candidate_current,
                    style: tokens.labelStyle.copyWith(color: tokens.accent),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
