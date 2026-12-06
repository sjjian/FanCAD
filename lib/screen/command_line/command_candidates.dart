import 'dart:math' as math;

import 'package:fancad_command/fancad_command.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n.dart';
import '../../services/command/command_runtime.dart';
import '../../services/command/prompt_view.dart';
import '../../services/workspace.dart';
import '../widgets/tokens.dart';

/// Gap between the field top and the bottom of the candidate list.
@visibleForTesting
const commandCandidateGap = 4.0;

/// Widest the list may grow, so a long block or layer name stays a popup.
@visibleForTesting
const commandCandidateMaxWidth = 360.0;

/// The existing-name list above the command field.
///
/// It reads the active [CommandPromptState], so typing, arrow keys and Escape
/// all change one source of truth. A pick hands the value back through the
/// normal command-line submit path instead of bypassing it.
///
/// The list floats in the [Overlay] and is anchored to the field, not to the
/// command card: it can sit four pixels above the field while the card keeps
/// its height, and it never pushes the canvas or the action bar around.
class CommandCandidates extends ConsumerStatefulWidget {
  const CommandCandidates({
    super.key,
    required this.workspace,
    required this.onPick,
    required this.anchor,
    required this.tapRegionGroupId,
  });

  final Workspace workspace;
  final ValueChanged<String> onPick;

  /// Leader on the command field. The list follows its left edge.
  final LayerLink anchor;

  /// Shared with the field, so a tap on the list is not an outside tap.
  final Object tapRegionGroupId;

  @override
  ConsumerState<CommandCandidates> createState() => _CommandCandidatesState();
}

class _CommandCandidatesState extends ConsumerState<CommandCandidates> {
  final OverlayPortalController _portal = OverlayPortalController();

  @override
  void initState() {
    super.initState();
    // The overlay child stays mounted and renders nothing while no list is
    // due. Showing it on demand would add a frame between the key and the
    // list, and the controller would start hidden after every re-attach.
    _portal.show();
  }

  @override
  Widget build(BuildContext context) {
    // A new prompt changes the active session's state object, so rebuild with
    // the prompt rather than only when the field text changes.
    final activeId = ref.watch(
      workspaceNotifierProvider.select((state) => state.activeSessionId),
    );
    // Form prompts have no command state; the pending request rebuilds this
    // list when a prompt opens or closes.
    ref.watch(pendingPromptProvider);
    // The field's width decides the list's width, and a window resize is the
    // only thing that changes it without an input event.
    MediaQuery.sizeOf(context);
    final commandState = activeId == null
        ? const CommandState.idle()
        : ref.watch(commandViewProvider(activeId));
    final controllerInput = commandState is CommandRunning
        ? commandState.input
        : null;
    final controls = activeId == null
        ? null
        : widget.workspace.promptControlsFor(activeId);
    if (controllerInput == null && controls != null) {
      ref.watch(promptViewProvider(controls));
    }
    final view = controllerInput ?? controls?.view;
    final tab = widget.workspace.active;
    final search = tab != null && !tab.isStartPage && !tab.isOpeningShell
        ? tab.textSearch
        : null;
    return ListenableBuilder(
      listenable: Listenable.merge([?search]),
      builder: (context, _) => OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (context) =>
            _buildOverlay(context, view, searching: search?.open == true),
      ),
    );
  }

  Widget _buildOverlay(
    BuildContext context,
    CommandInputView? state, {
    required bool searching,
  }) {
    // Search mode uses the same field for drawn text. A command's candidate
    // list must not sit on top of those results.
    if (searching || state == null || !state.candidatesOpen) {
      return const SizedBox.shrink();
    }
    final width = _widthFor();
    if (width <= 0) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.topLeft,
      child: CompositedTransformFollower(
        link: widget.anchor,
        showWhenUnlinked: false,
        targetAnchor: Alignment.topLeft,
        followerAnchor: Alignment.bottomLeft,
        offset: const Offset(0, -commandCandidateGap),
        child: SizedBox(
          width: width,
          child: TapRegion(
            groupId: widget.tapRegionGroupId,
            child: _buildCard(context, state),
          ),
        ),
      ),
    );
  }

  /// The list defaults to the field width. Capping it keeps long names from
  /// turning the popup into a panel, and the field already ends before the
  /// card does, so the list can never reach the window edge.
  double _widthFor() {
    final fieldWidth = widget.anchor.leaderSize?.width ?? 0;
    final basis = fieldWidth > 0 ? fieldWidth : commandCandidateMaxWidth;
    return math.min(commandCandidateMaxWidth, basis);
  }

  Widget _buildCard(BuildContext context, CommandInputView state) {
    final tokens = context.tokens;
    final l10n = context.l10n;
    final empty = state.candidates.isEmpty;
    return Material(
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
                    style: tokens.bodyStyle.copyWith(color: tokens.textMuted),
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
                      onTap: () => widget.onPick(candidate.value),
                    );
                  },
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
