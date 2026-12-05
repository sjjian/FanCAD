import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n.dart';
import '../../services/workspace.dart';
import '../widgets/tokens.dart';
import '../widgets/widgets.dart';
import 'block_editor_dialog.dart';
import 'command_dialogs.dart';

/// Named block definitions for the drawing open in front.
///
/// A row opens that definition on the canvas. Insert, select and block info go
/// through the same commands as the command line, so a click here is undoable
/// in the same way as typing the command.
class BlocksPanel extends ConsumerStatefulWidget {
  const BlocksPanel({super.key, required this.workspace});

  final Workspace workspace;

  @override
  ConsumerState<BlocksPanel> createState() => _BlocksPanelState();
}

class _BlocksPanelState extends ConsumerState<BlocksPanel>
    with PanelFilterState<BlocksPanel> {
  @override
  String loadFilter() => widget.workspace.active?.panelFilter('blocks') ?? '';

  @override
  void storeFilter(String text) =>
      widget.workspace.active?.setPanelFilter('blocks', text);

  Workspace get _workspace => widget.workspace;

  @override
  Widget build(BuildContext context) {
    final activeId = ref.watch(
      workspaceNotifierProvider.select((s) => s.active?.id),
    );
    final tab = _workspace.active;
    if (tab == null || tab.isStartPage || tab.isOpeningShell) {
      return Column(
        key: const Key('blocks-panel'),
        children: [
          PanelHeader(
            title: context.l10n.blocks,
            actions: [
              FanCadIconButton(
                key: const Key('block-new'),
                icon: Icons.add,
                size: PanelHeader.actionSize,
                iconSize: PanelHeader.actionIconSize,
                tooltip: context.l10n.no_drawing_open,
                enabled: false,
                onPressed: null,
              ),
            ],
          ),
          Expanded(child: FanCadEmpty(message: context.l10n.no_drawing_open)),
        ],
      );
    }

    if (activeId != null) {
      ref.watch(
        documentTabNotifierProvider(
          activeId,
        ).select((s) => (s.contentEpoch, s.selectionEpoch)),
      );
    }
    return _blocksBody(context, tab);
  }

  Widget _blocksBody(BuildContext context, DocumentTab tab) {
    final tokens = context.tokens;
    final l10n = context.l10n;
    final document = tab.document;
    final blocks = document.insertableBlocks.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    // Count references across the whole drawing, including paper layouts and
    // nested block definitions; the same set drives the "unused" count.
    final counts = <String, int>{};
    for (final entity in document.entities) {
      if (entity is! InsertEntity) continue;
      final key = entity.blockName.toUpperCase();
      counts.update(key, (n) => n + 1, ifAbsent: () => 1);
    }
    final referenced = <String>{};
    for (final entity in document.entities) {
      if (entity is InsertEntity) {
        referenced.add(entity.blockName.toUpperCase());
      }
    }
    final unused = blocks
        .where(
          (block) =>
              !block.isXref && !referenced.contains(block.name.toUpperCase()),
        )
        .length;
    final xrefs = blocks.where((block) => block.isXref).length;
    final editing = document.editedBlockName?.toUpperCase();

    return Column(
      key: const Key('blocks-panel'),
      children: [
        PanelHeader(title: l10n.blocks, actions: [_newBlockButton(context)]),
        PanelFilterField(
          key: const Key('blocks-filter'),
          controller: filterController,
          hintText: l10n.filter_blocks,
        ),
        Expanded(
          child: ListenableBuilder(
            listenable: filterController,
            builder: (context, _) {
              final filter = filterController.text;
              final visible = filter.trim().isEmpty
                  ? blocks
                  : [
                      for (final block in blocks)
                        if (panelFilterMatches(filter, [
                          block.name,
                          block.description,
                        ]))
                          block,
                    ];
              return Column(
                children: [
                  Expanded(
                    child: visible.isEmpty
                        ? FanCadEmpty(
                            message: filter.trim().isEmpty
                                ? l10n.no_blocks
                                : l10n.no_blocks_match(filter.trim()),
                            icon: filter.trim().isEmpty
                                ? Icons.inbox_outlined
                                : Icons.search_off,
                          )
                        : ListView.builder(
                            itemCount: visible.length,
                            itemExtent: FanCadTokens.rowHeight,
                            itemBuilder: (context, index) {
                              final block = visible[index];
                              final count =
                                  counts[block.name.toUpperCase()] ?? 0;
                              final selected =
                                  editing == block.name.toUpperCase();
                              return _BlockRow(
                                block: block,
                                count: count,
                                selected: selected,
                                onEdit: () {
                                  if (selected) return;
                                  _workspace.run(
                                    'block.edit',
                                    args: {'name': block.name},
                                  );
                                },
                                onInsert: () => _insert(block.name),
                                onSelect: count == 0
                                    ? null
                                    : () => _workspace.run(
                                        'select.query',
                                        args: {'block': block.name},
                                      ),
                                onInfo: block.isXref
                                    ? null
                                    : () => _editInfo(block),
                                onReload: block.isXref
                                    ? () => _workspace.run(
                                        'xref.reload',
                                        args: {'name': block.name},
                                      )
                                    : null,
                                onBind: block.isXref
                                    ? () => _workspace.run(
                                        'xref.bind',
                                        args: {'name': block.name},
                                      )
                                    : null,
                                onDetach: block.isXref
                                    ? () => _workspace.run(
                                        'xref.detach',
                                        args: {'name': block.name},
                                      )
                                    : null,
                                onDelete: block.isXref
                                    ? null
                                    : () => _delete(block),
                              );
                            },
                          ),
                  ),
                  Container(
                    height: FanCadTokens.statusBarHeight,
                    padding: const EdgeInsets.symmetric(
                      horizontal: FanCadTokens.space3,
                    ),
                    alignment: Alignment.centerLeft,
                    decoration: BoxDecoration(
                      border: Border(top: BorderSide(color: tokens.border)),
                    ),
                    child: Text(
                      _summary(
                        l10n,
                        total: blocks.length,
                        shown: visible.length,
                        unused: unused,
                        xrefs: xrefs,
                        filtered: filter.trim().isNotEmpty,
                      ),
                      style: tokens.labelStyle,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  /// Opens the visual block-creation flow, then the block editor.
  /// Turning drawing objects into a block stays on the BLOCK command line.
  Widget _newBlockButton(BuildContext context) {
    return FanCadIconButton(
      key: const Key('block-new'),
      icon: Icons.add,
      size: PanelHeader.actionSize,
      iconSize: PanelHeader.actionIconSize,
      tooltip: context.l10n.new_block,
      onPressed: _createBlock,
    );
  }

  Future<void> _createBlock() async {
    final tab = _workspace.active;
    if (tab == null) return;
    final values = await showBlockCreateDialog(context, document: tab.document);
    if (!mounted || values == null) return;
    await _workspace.run(
      'block.new',
      args: {'name': values.name, 'description': values.description},
    );
  }

  Future<void> _editInfo(BlockRecord block) async {
    final tab = _workspace.active;
    if (tab == null) return;
    final values = await showBlockInfoDialog(
      context,
      document: tab.document,
      block: block,
    );
    if (!mounted || values == null) return;
    final args = <String, Object?>{'name': block.name};
    if (values.name != block.name) args['newName'] = values.name;
    if (values.description != block.description) {
      args['description'] = values.description;
    }
    if (args.length == 1) return;
    await _workspace.run('block.update', args: args);
  }

  Future<void> _delete(BlockRecord block) async {
    await _workspace.run('block.delete', args: {'name': block.name});
  }

  Future<void> _insert(String name) async {
    if (_workspace.active?.document.isEditingBlock ?? false) {
      final closed = await _workspace.run('block.close');
      if (closed.status != CommandStatus.ok || !mounted) return;
    }
    await insertBlockFromGui(context, _workspace, name);
  }

  static String _summary(
    AppLocalizations l10n, {
    required int total,
    required int shown,
    required int unused,
    required int xrefs,
    required bool filtered,
  }) {
    final parts = <String>[
      filtered ? l10n.blocks_shown_of(shown, total) : _count(l10n, total),
      if (unused == 1) l10n.blocks_unused_one,
      if (unused > 1) l10n.blocks_unused_many(unused),
      if (xrefs == 1) l10n.blocks_xref_one,
      if (xrefs > 1) l10n.blocks_xref_many(xrefs),
    ];
    return parts.join(' · ');
  }

  static String _count(AppLocalizations l10n, int total) =>
      total == 1 ? l10n.blocks_count_one : l10n.blocks_count_many(total);
}

class _BlockRow extends StatelessWidget {
  const _BlockRow({
    required this.block,
    required this.count,
    required this.selected,
    required this.onEdit,
    required this.onInsert,
    required this.onSelect,
    required this.onInfo,
    required this.onReload,
    required this.onBind,
    required this.onDetach,
    required this.onDelete,
  });

  final BlockRecord block;
  final int count;
  final bool selected;
  final VoidCallback onEdit;
  final VoidCallback onInsert;
  final VoidCallback? onSelect;
  final VoidCallback? onInfo;
  final VoidCallback? onReload;
  final VoidCallback? onBind;
  final VoidCallback? onDetach;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final l10n = context.l10n;
    final hint = selected
        ? l10n.editing_block_row_hint
        : l10n.edit_block_row_hint;
    final description = block.description.trim();
    return Tooltip(
      message: description.isEmpty ? hint : '$description\n\n$hint',
      waitDuration: const Duration(milliseconds: 700),
      child: FanCadRow(
        key: Key('block-row-${block.name}'),
        isSelected: selected,
        onTap: onEdit,
        padding: const EdgeInsets.only(
          left: FanCadTokens.space3,
          right: FanCadTokens.space2,
        ),
        child: Row(
          children: [
            Icon(
              block.isXref ? Icons.link : Icons.widgets_outlined,
              key: block.isXref ? Key('block-xref-${block.name}') : null,
              size: FanCadTokens.iconSmall,
              color: selected ? tokens.accent : tokens.textFaint,
              semanticLabel: block.isXref ? l10n.block_xref : null,
            ),
            const SizedBox(width: FanCadTokens.space2),
            Expanded(
              child: Text(
                block.name,
                style: tokens.bodyStyle.copyWith(
                  color: tokens.text,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            SizedBox(
              width: 40,
              child: Text(
                '$count',
                style: tokens.labelStyle,
                textAlign: TextAlign.right,
              ),
            ),
            const SizedBox(width: FanCadTokens.space2),
            FanCadIconButton(
              key: Key('block-insert-${block.name}'),
              icon: Icons.open_in_new,
              tooltip: l10n.block_insert,
              size: PanelHeader.actionSize + 4,
              visualSize: PanelHeader.rowActionSize + 2,
              iconSize: FanCadTokens.iconSmall,
              onPressed: onInsert,
            ),
            PanelMoreButton<_BlockAction>(
              key: Key('block-more-${block.name}'),
              tooltip: l10n.more_actions,
              actions: [
                PanelMenuAction(
                  value: _BlockAction.info,
                  key: const Key('block-menu-info'),
                  label: l10n.edit_block_info_action,
                  icon: Icons.edit_outlined,
                  enabled: onInfo != null,
                  disabledReason: block.isXref
                      ? l10n.block_xref_info_read_only
                      : null,
                ),
                PanelMenuAction(
                  value: _BlockAction.select,
                  label: onSelect == null
                      ? l10n.block_no_references
                      : count == 1
                      ? l10n.block_select_references_one
                      : l10n.block_select_references_many(count),
                  icon: Icons.select_all,
                  enabled: onSelect != null,
                ),
                if (onReload != null)
                  PanelMenuAction(
                    value: _BlockAction.reload,
                    label: l10n.reload,
                    icon: Icons.refresh,
                  ),
                if (onBind != null)
                  PanelMenuAction(
                    value: _BlockAction.bind,
                    label: l10n.bind_xref,
                    icon: Icons.link,
                  ),
                if (onDelete != null)
                  PanelMenuAction(
                    value: _BlockAction.delete,
                    key: const Key('block-menu-delete'),
                    label: l10n.delete_block,
                    icon: Icons.delete_outline,
                    enabled: !selected,
                    disabledReason: selected
                        ? l10n.block_close_before_delete
                        : null,
                    danger: true,
                  ),
                if (onDetach != null)
                  PanelMenuAction(
                    value: _BlockAction.detach,
                    label: l10n.detach_xref,
                    icon: Icons.link_off,
                    danger: true,
                  ),
              ],
              onSelected: (action) {
                switch (action) {
                  case _BlockAction.select:
                    onSelect?.call();
                  case _BlockAction.info:
                    onInfo?.call();
                  case _BlockAction.reload:
                    onReload?.call();
                  case _BlockAction.bind:
                    onBind?.call();
                  case _BlockAction.detach:
                    onDetach?.call();
                  case _BlockAction.delete:
                    onDelete?.call();
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

enum _BlockAction { select, info, reload, bind, detach, delete }
