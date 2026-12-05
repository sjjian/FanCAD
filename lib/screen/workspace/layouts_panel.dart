import 'package:fancad_core/fancad_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n.dart';
import '../../services/workspace.dart';
import '../widgets/tokens.dart';
import '../widgets/widgets.dart';
import 'layout_editor_dialog.dart';

/// Model and paper layouts in the left sidebar.
///
/// The document already stores layouts and `layout.update` switches the active
/// block. Without this panel a paper tab is invisible: the user has a sheet and
/// viewports, but no way to open them from the window.
class LayoutsPanel extends ConsumerWidget {
  const LayoutsPanel({super.key, required this.workspace});

  final Workspace workspace;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeId = ref.watch(
      workspaceNotifierProvider.select((s) => s.active?.id),
    );
    final tab = workspace.active;
    if (tab == null || tab.isStartPage || tab.isOpeningShell) {
      return Column(
        key: const Key('layouts-panel'),
        children: [
          PanelHeader(
            title: context.l10n.layouts,
            actions: const [_AddLayoutButton(enabled: false)],
          ),
          Expanded(child: FanCadEmpty(message: context.l10n.no_drawing_open)),
        ],
      );
    }

    if (activeId != null) {
      ref.watch(
        documentTabNotifierProvider(activeId).select((s) => s.contentEpoch),
      );
    }
    return _layoutsBody(context, tab);
  }

  Widget _layoutsBody(BuildContext context, DocumentTab tab) {
    final layouts = [...tab.document.layouts]..sort(_compareLayouts);
    final active = tab.document.activeLayoutName;
    final maximized = tab.maximizedLayoutName;

    return Column(
      key: const Key('layouts-panel'),
      children: [
        PanelHeader(
          title: context.l10n.layouts,
          actions: [_AddLayoutButton(onTap: () => _create(context, tab))],
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: FanCadTokens.space1),
            itemCount: layouts.length,
            itemBuilder: (context, index) {
              final layout = layouts[index];
              return _LayoutRow(
                layout: layout,
                selected: layout.name == active,
                isMaximized: maximized == layout.name,
                onSelect: () {
                  if (maximized == layout.name) {
                    workspace.run('layout.vpmin');
                    return;
                  }
                  if (layout.name == active) return;
                  workspace.run(
                    'layout.update',
                    args: {'name': layout.name, 'makeActive': true},
                  );
                },
                onEdit: layout.isModelSpace
                    ? null
                    : () => _edit(context, tab, layout),
                onCopy: layout.isModelSpace
                    ? null
                    : () => workspace.run(
                        'layout.copy',
                        args: {'name': layout.name},
                      ),
                onNewViewport: layout.isModelSpace
                    ? null
                    : () => _newViewport(tab, layout),
                onDelete: layout.isModelSpace
                    ? null
                    : () => workspace.run(
                        'layout.delete',
                        args: {'name': layout.name},
                      ),
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> _create(BuildContext context, DocumentTab tab) async {
    final args = await showLayoutEditor(context, document: tab.document);
    if (!context.mounted || args == null) return;
    await workspace.run('layout.new', args: args);
  }

  Future<void> _edit(
    BuildContext context,
    DocumentTab tab,
    Layout layout,
  ) async {
    final args = await showLayoutEditor(
      context,
      document: tab.document,
      layout: layout,
    );
    if (!context.mounted || args == null) return;
    await workspace.run('layout.update', args: args);
  }

  Future<void> _newViewport(DocumentTab tab, Layout layout) async {
    if (tab.document.activeLayoutName != layout.name) {
      final switched = await workspace.run(
        'layout.update',
        args: {'name': layout.name, 'makeActive': true},
      );
      if (!switched.isOk || !identical(workspace.active, tab)) return;
    }
    await workspace.run('layout.mview');
  }

  static int _compareLayouts(Layout a, Layout b) {
    if (a.isModelSpace != b.isModelSpace) {
      return a.isModelSpace ? -1 : 1;
    }
    return a.tabOrder.compareTo(b.tabOrder);
  }
}

class _AddLayoutButton extends StatelessWidget {
  const _AddLayoutButton({this.onTap, this.enabled = true});

  final VoidCallback? onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return FanCadIconButton(
      key: const Key('layout-new-tab'),
      icon: Icons.add,
      size: PanelHeader.actionSize,
      iconSize: PanelHeader.actionIconSize,
      tooltip: enabled
          ? context.l10n.new_paper_layout
          : context.l10n.no_drawing_open,
      enabled: enabled,
      onPressed: onTap,
    );
  }
}

class _LayoutRow extends StatelessWidget {
  const _LayoutRow({
    required this.layout,
    required this.selected,
    required this.isMaximized,
    required this.onSelect,
    required this.onEdit,
    required this.onCopy,
    required this.onNewViewport,
    required this.onDelete,
  });

  final Layout layout;
  final bool selected;
  final bool isMaximized;
  final VoidCallback onSelect;
  final VoidCallback? onEdit;
  final VoidCallback? onCopy;
  final VoidCallback? onNewViewport;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final l10n = context.l10n;
    final paper = layout.isModelSpace
        ? l10n.model_space
        : [
            l10n.paper_size_mm(
              layout.paperWidth.toStringAsFixed(0),
              layout.paperHeight.toStringAsFixed(0),
            ),
            if (layout.viewports.isNotEmpty)
              layout.viewports.length == 1
                  ? l10n.viewport_one
                  : l10n.viewport_many(layout.viewports.length),
          ].join(' · ');
    return FanCadTab(
      key: Key('layout-tab-${layout.name}'),
      style: FanCadTabStyle.row,
      selected: selected,
      focusable: true,
      padding: const EdgeInsets.only(
        left: FanCadTokens.space3,
        right: FanCadTokens.space2,
      ),
      onTap: onSelect,
      tooltip: [
        paper,
        if (isMaximized) l10n.viewport_maximised,
        if (!layout.isModelSpace) l10n.layout_more_hint,
      ].join('\n'),
      child: Row(
        children: [
          Icon(
            layout.isModelSpace
                ? Icons.grid_on_outlined
                : Icons.description_outlined,
            size: FanCadTokens.iconSmall,
            color: selected ? tokens.accent : tokens.textMuted,
          ),
          const SizedBox(width: FanCadTokens.space2),
          Expanded(
            child: Text(
              layout.name,
              overflow: TextOverflow.ellipsis,
              style: tokens.labelStyle.copyWith(
                color: selected ? tokens.text : tokens.textMuted,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
          if (isMaximized) ...[
            const SizedBox(width: FanCadTokens.space1),
            Icon(
              Icons.fullscreen,
              size: FanCadTokens.iconSmall,
              color: tokens.accent,
            ),
          ],
          // Model space has no row menu; the disabled button keeps the name
          // column aligned with paper layouts without a hand-sized spacer.
          if (layout.isModelSpace)
            FanCadIconButton(
              icon: Icons.more_horiz,
              onPressed: null,
              enabled: false,
              size: PanelHeader.actionSize,
              visualSize: PanelHeader.rowActionSize,
              iconSize: FanCadTokens.iconSmall,
            )
          else
            PanelMoreButton<_LayoutAction>(
              key: Key('layout-more-${layout.name}'),
              tooltip: l10n.more_actions,
              actions: [
                PanelMenuAction(
                  value: _LayoutAction.edit,
                  key: const Key('layout-menu-edit'),
                  label: l10n.edit_layout_action,
                  icon: Icons.edit_outlined,
                ),
                PanelMenuAction(
                  value: _LayoutAction.copy,
                  label: l10n.duplicate,
                  icon: Icons.copy_outlined,
                ),
                PanelMenuAction(
                  value: _LayoutAction.newViewport,
                  label: l10n.new_viewport,
                  icon: Icons.crop_free,
                ),
                PanelMenuAction(
                  value: _LayoutAction.delete,
                  label: l10n.delete_layout,
                  icon: Icons.delete_outline,
                  danger: true,
                ),
              ],
              onSelected: (action) {
                switch (action) {
                  case _LayoutAction.edit:
                    onEdit?.call();
                  case _LayoutAction.copy:
                    onCopy?.call();
                  case _LayoutAction.newViewport:
                    onNewViewport?.call();
                  case _LayoutAction.delete:
                    onDelete?.call();
                }
              },
            ),
        ],
      ),
    );
  }
}

enum _LayoutAction { edit, copy, newViewport, delete }
