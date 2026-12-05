import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n.dart';
import '../../services/workspace.dart';
import '../widgets/tokens.dart';
import '../widgets/widgets.dart';
import 'layer_editor_dialog.dart';

/// The layer manager.
///
/// Every mutation here goes through a command rather than touching the document,
/// which is why toggling a layer off is undoable and why the same toggle is
/// available to a plugin and to the AI. A panel that wrote directly to the model
/// would be the one place the "single write path" rule leaked.
class LayersPanel extends ConsumerStatefulWidget {
  const LayersPanel({super.key, required this.workspace});

  final Workspace workspace;

  @override
  ConsumerState<LayersPanel> createState() => _LayersPanelState();
}

class _LayersPanelState extends ConsumerState<LayersPanel>
    with PanelFilterState<LayersPanel> {
  @override
  String loadFilter() => widget.workspace.active?.panelFilter('layers') ?? '';

  @override
  void storeFilter(String text) =>
      widget.workspace.active?.setPanelFilter('layers', text);

  Workspace get _workspace => widget.workspace;

  @override
  Widget build(BuildContext context) {
    final activeId = ref.watch(
      workspaceNotifierProvider.select((s) => s.active?.id),
    );
    final tokens = context.tokens;
    final tab = _workspace.active;
    if (tab == null || tab.isStartPage || tab.isOpeningShell) {
      // The header stays even with nothing to list, so a closed workspace looks
      // empty rather than broken. Its actions stay visible but disabled.
      return Column(
        children: [
          PanelHeader(
            title: context.l10n.layers,
            actions: [
              FanCadIconButton(
                key: const Key('layer-show-all'),
                icon: Icons.visibility_outlined,
                size: PanelHeader.actionSize,
                iconSize: PanelHeader.compactActionIconSize,
                tooltip: context.l10n.no_drawing_open,
                enabled: false,
                onPressed: null,
              ),
              FanCadIconButton(
                key: const Key('layer-new'),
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
        documentTabNotifierProvider(activeId).select((s) => s.contentEpoch),
      );
    }
    return _layersBody(context, tokens, tab);
  }

  Widget _layersBody(
    BuildContext context,
    FanCadTokens tokens,
    DocumentTab tab,
  ) {
    final counts = <String, int>{};
    for (final entity in tab.document.entities) {
      counts.update(entity.props.layer, (n) => n + 1, ifAbsent: () => 1);
    }
    final layers = tab.document.layers.values.toList()
      ..sort((a, b) => _compareLayerNames(a.name, b.name));
    final hiddenCount = layers.where((layer) => !layer.visible).length;
    final lockedCount = layers.where((layer) => layer.locked).length;
    final palette = tokens.isDark ? AciPalette.dark : AciPalette.light;

    return Column(
      children: [
        PanelHeader(
          title: context.l10n.layers,
          actions: [
            FanCadIconButton(
              icon: Icons.visibility_outlined,
              size: PanelHeader.actionSize,
              iconSize: PanelHeader.compactActionIconSize,
              tooltip: hiddenCount == 0
                  ? context.l10n.all_layers_on
                  : hiddenCount == 1
                  ? context.l10n.show_hidden_layers_one
                  : context.l10n.show_hidden_layers_many(hiddenCount),
              enabled: hiddenCount > 0,
              onPressed: () => _workspace.run('layer.showAll'),
            ),
            FanCadIconButton(
              icon: Icons.add,
              size: PanelHeader.actionSize,
              iconSize: PanelHeader.actionIconSize,
              tooltip: context.l10n.new_layer,
              onPressed: _create,
            ),
          ],
        ),
        PanelFilterField(
          key: const Key('layers-filter'),
          controller: filterController,
          hintText: context.l10n.filter_layers,
        ),
        Expanded(
          child: ListenableBuilder(
            listenable: filterController,
            builder: (context, _) {
              final filter = filterController.text;
              final visible = filter.trim().isEmpty
                  ? layers
                  : [
                      for (final layer in layers)
                        if (panelFilterMatches(filter, [layer.name])) layer,
                    ];
              return Column(
                children: [
                  Expanded(
                    child: visible.isEmpty
                        ? FanCadEmpty(
                            message: filter.trim().isEmpty
                                ? context.l10n.no_layers
                                : context.l10n.no_layers_match(filter.trim()),
                            icon: filter.trim().isEmpty
                                ? Icons.inbox_outlined
                                : Icons.search_off,
                          )
                        : ListView.builder(
                            itemCount: visible.length,
                            itemExtent: FanCadTokens.rowHeight,
                            itemBuilder: (context, index) {
                              final layer = visible[index];
                              return _LayerRow(
                                key: Key('layer-row-${layer.name}'),
                                layer: layer,
                                color: palette.colorOf(layer.color),
                                count: counts[layer.name] ?? 0,
                                isCurrent:
                                    layer.name == tab.document.currentLayer,
                                onSetCurrent:
                                    layer.name == tab.document.currentLayer
                                    ? null
                                    : () => _workspace.run(
                                        'layer.setCurrent',
                                        args: {'name': layer.name},
                                      ),
                                onToggleVisible: () => _workspace.run(
                                  'layer.toggleVisible',
                                  args: {'name': layer.name},
                                ),
                                onToggleLock: () => _workspace.run(
                                  'layer.toggleLock',
                                  args: {'name': layer.name},
                                ),
                                onIsolate: () => _workspace.run(
                                  'layer.isolate',
                                  args: {'name': layer.name},
                                ),
                                onSelect: () => _workspace.run(
                                  'select.query',
                                  args: {'layer': layer.name},
                                ),
                                onEdit: () => _edit(layer),
                                onDelete: _canDelete(layer)
                                    ? () => _workspace.run(
                                        'layer.delete',
                                        args: {'name': layer.name},
                                      )
                                    : null,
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
                      _layerSummary(
                        context.l10n,
                        total: layers.length,
                        shown: visible.length,
                        hidden: hiddenCount,
                        locked: lockedCount,
                        current: tab.document.currentLayer,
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

  Future<void> _create() async {
    final tab = _workspace.active;
    if (tab == null) return;
    final args = await showLayerEditor(context, document: tab.document);
    if (!mounted || args == null) return;
    await _workspace.run('layer.new', args: args);
  }

  Future<void> _edit(LayerDef layer) async {
    final tab = _workspace.active;
    if (tab == null) return;
    final args = await showLayerEditor(
      context,
      document: tab.document,
      layer: layer,
    );
    if (!mounted || args == null) return;
    await _workspace.run('layer.update', args: args);
  }

  static bool _canDelete(LayerDef layer) =>
      layer.name != '0' && layer.name.toLowerCase() != 'defpoints';

  /// Sorts numerically where names are numeric, which is what makes a drawing
  /// with layers 1, 2 and 10 list in that order instead of 1, 10, 2.
  static int _compareLayerNames(String a, String b) {
    final numberA = int.tryParse(a);
    final numberB = int.tryParse(b);
    if (numberA != null && numberB != null) return numberA.compareTo(numberB);
    return a.toLowerCase().compareTo(b.toLowerCase());
  }

  static String _layerSummary(
    AppLocalizations l10n, {
    required int total,
    required int shown,
    required int hidden,
    required int locked,
    required String current,
    required bool filtered,
  }) {
    final parts = <String>[
      filtered
          ? l10n.layers_shown_of(shown, total)
          : total == 1
          ? l10n.layers_count_one
          : l10n.layers_count_many(total),
      if (hidden == 1) l10n.layers_hidden_one,
      if (hidden > 1) l10n.layers_hidden_many(hidden),
      if (locked == 1) l10n.layers_locked_one,
      if (locked > 1) l10n.layers_locked_many(locked),
      l10n.current_layer_named(current),
    ];
    return parts.join(' · ');
  }
}

class _LayerRow extends StatelessWidget {
  const _LayerRow({
    super.key,
    required this.layer,
    required this.color,
    required this.count,
    required this.isCurrent,
    required this.onSetCurrent,
    required this.onToggleVisible,
    required this.onToggleLock,
    required this.onIsolate,
    required this.onSelect,
    required this.onEdit,
    required this.onDelete,
  });

  final LayerDef layer;
  final Color color;
  final int count;
  final bool isCurrent;
  final VoidCallback? onSetCurrent;
  final VoidCallback onToggleVisible;
  final VoidCallback onToggleLock;
  final VoidCallback onIsolate;
  final VoidCallback onSelect;
  final VoidCallback onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final l10n = context.l10n;
    final dimmed = !layer.isEffectivelyVisible;

    return Tooltip(
      message: isCurrent
          ? l10n.current_layer_row_hint
          : l10n.make_current_row_hint,
      waitDuration: const Duration(milliseconds: 700),
      child: FanCadRow(
        isSelected: isCurrent,
        onTap: onSetCurrent,
        padding: const EdgeInsets.only(
          left: FanCadTokens.space2,
          right: FanCadTokens.space2,
        ),
        child: Row(
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: color.withValues(alpha: dimmed ? 0.35 : 1),
                border: Border.all(
                  color: isCurrent ? tokens.accent : tokens.border,
                  width: isCurrent ? 1.5 : 1,
                ),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: FanCadTokens.space2),
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      layer.name,
                      style: tokens.bodyStyle.copyWith(
                        color: dimmed ? tokens.textFaint : tokens.text,
                        fontWeight: isCurrent
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (layer.frozen) ...[
                    const SizedBox(width: FanCadTokens.space1),
                    Icon(
                      Icons.ac_unit,
                      size: FanCadTokens.iconSmall,
                      color: tokens.textFaint,
                    ),
                  ],
                ],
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
              icon: layer.visible
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              tooltip: layer.visible ? l10n.turn_layer_off : l10n.turn_layer_on,
              size: PanelHeader.actionSize,
              visualSize: PanelHeader.rowActionSize,
              iconSize: FanCadTokens.iconSmall,
              isActive: layer.visible,
              onPressed: onToggleVisible,
            ),
            FanCadIconButton(
              icon: layer.locked ? Icons.lock_outline : Icons.lock_open,
              tooltip: layer.locked ? l10n.unlock_layer : l10n.lock_layer,
              size: PanelHeader.actionSize,
              visualSize: PanelHeader.rowActionSize,
              iconSize: FanCadTokens.iconSmall,
              isActive: layer.locked,
              onPressed: onToggleLock,
            ),
            PanelMoreButton<_LayerAction>(
              key: Key('layer-more-${layer.name}'),
              tooltip: l10n.more_actions,
              actions: [
                PanelMenuAction(
                  value: _LayerAction.edit,
                  key: const Key('layer-menu-edit'),
                  label: l10n.edit_layer_action,
                  icon: Icons.edit_outlined,
                ),
                PanelMenuAction(
                  value: _LayerAction.isolate,
                  label: l10n.isolate_layer,
                  icon: Icons.filter_alt_outlined,
                ),
                PanelMenuAction(
                  value: _LayerAction.select,
                  label: count == 0
                      ? l10n.no_objects_on_layer
                      : count == 1
                      ? l10n.select_objects_one
                      : l10n.select_objects_many(count),
                  icon: Icons.select_all,
                  enabled: count > 0,
                ),
                PanelMenuAction(
                  value: _LayerAction.delete,
                  label: onDelete == null
                      ? l10n.layer_cannot_delete
                      : l10n.delete_layer,
                  icon: Icons.delete_outline,
                  enabled: onDelete != null,
                  danger: true,
                ),
              ],
              onSelected: (action) {
                switch (action) {
                  case _LayerAction.isolate:
                    onIsolate();
                  case _LayerAction.select:
                    onSelect();
                  case _LayerAction.edit:
                    onEdit();
                  case _LayerAction.delete:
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

enum _LayerAction { isolate, select, edit, delete }
