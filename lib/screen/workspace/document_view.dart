import 'dart:async';
import 'dart:math' as math;

import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../commands/edit/helpers.dart';
import '../../commands/keybindings.dart';
import '../../l10n/l10n.dart';
import '../../models/workspace.dart';
import '../../services/assistant.dart';
import '../../services/command_line.dart';
import '../../services/shx_fonts.dart';
import '../../services/workspace.dart';
import '../command_line/dynamic_input_hud.dart';
import '../widgets/tokens.dart';
import '../widgets/widgets.dart';
import 'attribute_edit_dialog.dart';
import 'double_click.dart';
import 'export_panel.dart';
import 'text_edit_overlay.dart';

/// The drawing area for one tab.
///
/// Thin on purpose: the canvas widget owns rendering and the tool controller owns
/// interaction, so all this does is connect them and route typing. A point
/// prompt with a base point sends keys to the cursor HUD; everything else
/// lands on the command line.
class DocumentView extends ConsumerStatefulWidget {
  const DocumentView({
    super.key,
    required this.workspace,
    required this.tab,
    required this.commandLineFocus,
    this.onAddSelectionToChat,
  });

  final Workspace workspace;
  final DocumentTab tab;

  /// Typing over the canvas lands here unless the dynamic-input HUD is up.
  final FocusNode commandLineFocus;

  /// Puts the current selection on the next assistant message.
  final VoidCallback? onAddSelectionToChat;

  @override
  ConsumerState<DocumentView> createState() => _DocumentViewState();
}

class _DocumentViewState extends ConsumerState<DocumentView> {
  final GlobalKey<CadCanvasState> _canvasKey = GlobalKey<CadCanvasState>();
  final GlobalKey<DynamicInputHudState> _dynHudKey =
      GlobalKey<DynamicInputHudState>();
  final FocusNode _dynDistanceFocus = FocusNode(debugLabel: 'dyn-distance');
  final FocusNode _dynAngleFocus = FocusNode(debugLabel: 'dyn-angle');
  int? _editingTextId;
  Vec2? _editingAnchor;
  CadEntity? _editingOriginal;
  CadEntity? _editingBlockLabel;
  bool _dynamicShown = false;
  late final _ExportWindowInput _windowInput = _ExportWindowInput(
    onCommit: (minX, minY, maxX, maxY) {
      widget.workspace.updateExport(
        window: ExportWindowModel(
          minX: minX,
          minY: minY,
          maxX: maxX,
          maxY: maxY,
        ),
      );
    },
  );
  late final _ExportWindowInput _bboxInput = _ExportWindowInput(
    onCommit: (minX, minY, maxX, maxY) {
      ref
          .read(assistantNotifierProvider.notifier)
          .pinBbox(minX, minY, maxX, maxY);
    },
  );

  @override
  void initState() {
    super.initState();
    _bind(widget.tab);
  }

  @override
  void didUpdateWidget(DocumentView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tab != widget.tab) {
      _restoreEditingOriginal(tab: oldWidget.tab, notify: true);
      oldWidget.tab.onGeometryInvalidated = null;
      oldWidget.tab.tools.onHudTypeIn = null;
      _editingTextId = null;
      _editingAnchor = null;
      _editingOriginal = null;
      _editingBlockLabel = null;
      _bind(widget.tab);
    }
  }

  @override
  void dispose() {
    _windowInput.dispose();
    _restoreEditingOriginal(notify: false);
    widget.tab.onGeometryInvalidated = null;
    widget.tab.tools.onHudTypeIn = null;
    _dynDistanceFocus.dispose();
    _dynAngleFocus.dispose();
    super.dispose();
  }

  /// Connects document changes to the tab renderer's caches.
  ///
  /// The canvas cannot listen to the document itself without knowing about
  /// sessions, and the tab cannot reach into the canvas's cache, so the tab
  /// exposes a hook and the view is what ties the knot.
  void _bind(DocumentTab tab) {
    _dynamicShown = tab.tools.showDynamicInput;
    tab.tools.onHudTypeIn = (character) {
      _dynHudKey.currentState?.takeTyping(character);
    };
    tab.onGeometryInvalidated = (change) {
      final canvas = _canvasKey.currentState;
      if (canvas != null) {
        canvas.applyDocumentChange(change);
        return;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _canvasKey.currentState?.applyDocumentChange(change);
      });
    };
  }

  /// Paper viewport interiors run VPMAX; a maximized model view runs VPMIN.
  /// Empty space does not zoom. A double-click on text opens a form card
  /// parked at the click. A double-click on a block reference with editable
  /// attributes opens the attribute dialog.
  void _onDoubleClick(Offset local) {
    final tab = widget.tab;
    final world = tab.viewport.viewport.toWorld(local);
    final hit = tab.renderer.picker.pickTopmost(
      tab.document,
      tab.viewport.viewport,
      world,
    );
    final commandRunning =
        ref.read(workspaceNotifierProvider).runningCommand != null;
    final target = canvasTextEditTarget(
      document: tab.document,
      entityId: hit?.entityId,
      commandRunning: commandRunning,
    );
    if (target != null) {
      tab.selection.replace([target.id]);
      setState(() {
        _editingTextId = target.id;
        _editingAnchor = world;
        _editingOriginal = target;
        _editingBlockLabel = target is DimensionEntity
            ? dimensionBlockLabel(tab.document, target)
            : null;
      });
      return;
    }
    final insert = canvasAttributeEditTarget(
      document: tab.document,
      entityId: hit?.entityId,
      commandRunning: commandRunning,
    );
    if (insert != null) {
      tab.selection.replace([insert.id]);
      unawaited(_editBlockAttributes(insert));
      return;
    }
    final action = canvasDoubleClick(
      layout: tab.document.activeLayout,
      point: world,
      isMaximized: tab.maximizedLayoutName != null,
    );
    if (action != null) {
      widget.workspace.run(action.id, args: action.args);
    }
  }

  Future<void> _editBlockAttributes(InsertEntity insert) async {
    final changed = await showAttributeEditDialog(
      context,
      blockName: insert.blockName,
      fields: attributeEditFields(widget.tab.document, insert),
    );
    if (!mounted || changed == null || changed.isEmpty) return;
    await widget.workspace.run(
      'edit.attedit',
      args: {
        'ids': [insert.id],
        'values': changed,
      },
    );
  }

  void _restoreEditingOriginal({DocumentTab? tab, required bool notify}) {
    final original = _editingOriginal;
    if (original == null) return;
    final document = (tab ?? widget.tab).document;
    if (document.entity(original.id) == null) return;
    document.replaceEntity(original);
    final label = _editingBlockLabel;
    if (label != null && document.entity(label.id) != null) {
      document.replaceEntity(label);
    }
    if (notify) {
      (tab ?? widget.tab).session.notifyExternalChange(
        DocumentChange(modified: [original.id, if (label != null) label.id]),
      );
    }
  }

  void _previewTextEdit(TextEditCommit live) {
    final original = _editingOriginal;
    if (original == null) return;
    final document = widget.tab.document;
    final next =
        textEditPreviewOf(original, live, document: document) ?? original;
    if (document.entity(original.id) == null) return;
    document.replaceEntity(next);
    final modified = <int>[original.id];
    if (original is DimensionEntity) {
      final label = editedDimensionBlockLabel(
        document,
        original,
        live.field,
        originalLabel: _editingBlockLabel,
        rotationRadians: live.rotation == null
            ? null
            : live.rotation! * math.pi / 180,
      );
      if (label != null) {
        document.replaceEntity(label);
        modified.add(label.id);
      }
    }
    widget.tab.session.notifyExternalChange(DocumentChange(modified: modified));
  }

  void _cancelTextEdit() {
    if (_editingTextId == null) return;
    _restoreEditingOriginal(notify: true);
    setState(() {
      _editingTextId = null;
      _editingAnchor = null;
      _editingOriginal = null;
      _editingBlockLabel = null;
    });
  }

  void _commitTextEdit(TextEditCommit commit) {
    final original = _editingOriginal;
    final labelOriginal = _editingBlockLabel;
    final id = _editingTextId;
    final document = widget.tab.document;
    final preview = id == null ? null : document.entity(id);
    final labelPreview = labelOriginal == null
        ? null
        : document.entity(labelOriginal.id);
    setState(() {
      _editingTextId = null;
      _editingAnchor = null;
      _editingOriginal = null;
      _editingBlockLabel = null;
    });
    if (original == null || id == null || preview == null) return;
    final stored = textEditCommitValue(original, commit.field);
    if (textEditRequiresContent(original) && stored.isEmpty) {
      document.replaceEntity(original);
      if (labelOriginal != null && document.entity(labelOriginal.id) != null) {
        document.replaceEntity(labelOriginal);
      }
      widget.tab.session.notifyExternalChange(
        DocumentChange(
          modified: [original.id, if (labelOriginal != null) labelOriginal.id],
        ),
      );
      return;
    }
    final dimChanged = !identical(preview, original);
    final labelChanged =
        labelOriginal != null &&
        labelPreview != null &&
        !identical(labelPreview, labelOriginal);
    if (!dimChanged && !labelChanged) return;
    widget.tab.session.edit('Edit Text', (transaction) {
      if (dimChanged) {
        transaction.applyRaw(
          ModifyEntityPatch(before: original, after: preview),
        );
      }
      if (labelChanged) {
        transaction.applyRaw(
          ModifyEntityPatch(before: labelOriginal, after: labelPreview),
        );
      }
    });
  }

  /// A click, not a drag. Deferred a frame so the pointer-up does not
  /// dismiss the menu as soon as it opens.
  void _openContextMenu(Offset local) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = context.findRenderObject();
      if (box is! RenderBox) return;
      final global = box.localToGlobal(local);
      final tab = widget.tab;
      final l10n = context.l10n;
      final selected = tab.selection.isNotEmpty;
      final hasClip = !widget.workspace.clipboard.isEmpty;
      final hasHidden = tab.document.activeEntities.any(
        (entity) => !entity.props.visible,
      );
      final running = ref.read(workspaceNotifierProvider).runningCommand;
      final runningTitle = running == null
          ? null
          : () {
              final descriptor = widget.workspace.commands.find(running);
              if (descriptor == null) return running;
              return l10n.commandTitle(descriptor.id, descriptor.title);
            }();
      String? chord(String id) =>
          shortcutLabelForCommand(widget.workspace.commands, id);
      showFanCadMenu<String>(
        context: context,
        position: RelativeRect.fromLTRB(
          global.dx,
          global.dy,
          global.dx + 1,
          global.dy + 1,
        ),
        placement: FanCadMenuPlacement.cursor,
        popUpAnimationStyle: AnimationStyle.noAnimation,
        items: [
          if (runningTitle != null)
            fanCadMenuItem(
              context,
              value: '__cancel__',
              label: l10n.cancel_named(runningTitle),
              shortcut: 'Esc',
            ),
          if (runningTitle != null) const PopupMenuDivider(),
          if (selected) ...[
            fanCadMenuItem(
              context,
              value: '__properties__',
              label: l10n.properties,
            ),
            fanCadMenuItem(
              context,
              value: 'view.zoomSelected',
              label: l10n.zoom_to_selection,
            ),
            fanCadMenuItem(
              context,
              key: const Key('canvas-find-text'),
              value: '__find__',
              label: l10n.find_text,
              shortcut: formatKeybinding('ctrl+f'),
            ),
            if (widget.onAddSelectionToChat != null)
              fanCadMenuItem(
                context,
                key: const Key('canvas-add-to-chat'),
                value: '__add_to_chat__',
                label: l10n.pin_into_chat,
                shortcut: fanCadShortcut('U', shift: true),
              ),
            const PopupMenuDivider(),
            fanCadMenuItem(
              context,
              value: 'edit.erase',
              label: l10n.erase,
              shortcut: 'E',
            ),
            fanCadMenuItem(
              context,
              value: 'edit.move',
              label: l10n.move,
              shortcut: 'M',
            ),
            fanCadMenuItem(
              context,
              value: 'edit.copy',
              label: l10n.copy,
              shortcut: 'CO',
            ),
            fanCadMenuItem(
              context,
              value: 'edit.copyClip',
              label: l10n.copy_to_clipboard,
              shortcut: formatKeybinding('ctrl+c'),
            ),
            fanCadMenuItem(
              context,
              value: 'edit.copyBase',
              label: l10n.copy_with_base,
              shortcut: chord('edit.copyBase'),
            ),
            fanCadMenuItem(
              context,
              value: 'edit.cutClip',
              label: l10n.cut,
              shortcut: chord('edit.cutClip'),
            ),
            fanCadMenuItem(
              context,
              value: 'view.isolateObjects',
              label: l10n.isolate,
              shortcut: chord('view.isolateObjects'),
            ),
            fanCadMenuItem(
              context,
              value: 'view.hideObjects',
              label: l10n.hide,
              shortcut: chord('view.hideObjects'),
            ),
            fanCadMenuItem(context, value: 'select.none', label: l10n.deselect),
          ] else ...[
            fanCadMenuItem(
              context,
              value: 'select.all',
              label: l10n.select_all,
            ),
            fanCadMenuItem(
              context,
              value: 'view.zoomExtents',
              label: l10n.zoom_extents,
            ),
            fanCadMenuItem(
              context,
              value: 'view.zoomWindow',
              label: l10n.zoom_window,
            ),
            fanCadMenuItem(
              context,
              key: const Key('canvas-find-text'),
              value: '__find__',
              label: l10n.find_text,
              shortcut: formatKeybinding('ctrl+f'),
            ),
          ],
          fanCadMenuItem(
            context,
            value: 'edit.pasteClip',
            label: l10n.paste,
            shortcut: chord('edit.pasteClip'),
            enabled: hasClip,
          ),
          fanCadMenuItem(
            context,
            value: 'edit.pasteOrig',
            label: l10n.paste_to_original,
            enabled: hasClip,
          ),
          fanCadMenuItem(
            context,
            value: 'edit.pasteBlock',
            label: l10n.paste_as_block,
            shortcut: chord('edit.pasteBlock'),
            enabled: hasClip,
          ),
          fanCadMenuItem(
            context,
            value: 'view.unisolateObjects',
            label: hasHidden
                ? l10n.show_hidden_objects
                : l10n.no_hidden_objects,
            enabled: hasHidden,
          ),
          fanCadMenuItem(
            context,
            key: const Key('canvas-export'),
            value: 'print.export',
            label: l10n.export_menu,
          ),
          const PopupMenuDivider(),
          fanCadMenuItem(
            context,
            value: 'edit.undo',
            label: tab.history.nextUndoLabel == null
                ? l10n.undo
                : l10n.undo_named(tab.history.nextUndoLabel!),
            shortcut: chord('edit.undo'),
            enabled: tab.history.canUndo,
          ),
          fanCadMenuItem(
            context,
            value: 'edit.redo',
            label: tab.history.nextRedoLabel == null
                ? l10n.redo
                : l10n.redo_named(tab.history.nextRedoLabel!),
            shortcut: chord('edit.redo'),
            enabled: tab.history.canRedo,
          ),
        ],
      ).then((id) {
        if (id == null || !mounted) return;
        if (id == '__cancel__') {
          widget.workspace.cancelActive();
          return;
        }
        if (id == '__properties__') {
          widget.workspace.revealPanel('properties');
          return;
        }
        if (id == '__find__') {
          ref.read(commandLineNotifierProvider.notifier).setPaletteOpen(false);
          tab.textSearch.request();
          return;
        }
        if (id == '__add_to_chat__') {
          widget.onAddSelectionToChat?.call();
          return;
        }
        widget.workspace.run(id);
      });
    });
  }

  void _onCanvasInput() {
    _dynHudKey.currentState?.syncFromCursor();
    final show = widget.tab.tools.showDynamicInput;
    if (show == _dynamicShown || !mounted) return;
    setState(() => _dynamicShown = show);
  }

  @override
  Widget build(BuildContext context) {
    final tab = widget.tab;
    // A font folder change rebuilds the canvas with a new SHX table; the table
    // itself lives on the notifier, so the revision is the watchable part.
    ref.watch(shxFontsNotifierProvider.select((status) => status.revision));
    final pending = ref.watch(
      workspaceNotifierProvider.select((s) => s.highlightIds),
    );
    final assistantBusy = ref.watch(
      workspaceNotifierProvider.select((s) => s.assistantBusy),
    );
    ref.watch(
      documentTabNotifierProvider(tab.session.id).select((s) => s.contentEpoch),
    );
    final chrome = ref.watch(
      workspaceNotifierProvider.select((s) {
        for (final session in s.sessions) {
          if (session.id == tab.session.id) {
            return (session.showGrid, session.isolatedLayers);
          }
        }
        return (true, null as Set<String>?);
      }),
    );
    final export = ref.watch(
      workspaceNotifierProvider.select(
        (state) => state.openExportOf(tab.session.id),
      ),
    );
    final bbox = ref.watch(
      assistantNotifierProvider.select(
        (state) => (state.pickingBbox, state.hoverFrameTab, state.hoverFrame),
      ),
    );
    final activeId = ref.watch(
      workspaceNotifierProvider.select((state) => state.activeSessionId),
    );
    ref.listen(
      workspaceNotifierProvider.select((state) => state.runningCommand),
      (previous, next) {
        if (next != null) {
          ref.read(assistantNotifierProvider.notifier).stopBboxPick();
        }
      },
    );
    ref.listen(
      workspaceNotifierProvider.select(
        (state) => state.openExportOf(state.activeSessionId ?? '')?.scope,
      ),
      (previous, next) {
        if (next == ExportScope.window) {
          ref.read(assistantNotifierProvider.notifier).stopBboxPick();
        }
      },
    );
    return _buildView(
      context,
      pending,
      assistantBusy,
      showGrid: chrome.$1,
      isolatedLayers: chrome.$2,
      export: export,
      pickingBbox: bbox.$1 && activeId == tab.session.id,
      hoverFrame: bbox.$2 == tab.session.id ? bbox.$3 : null,
    );
  }

  OverlayModel _readOverlay(List<int> pending, ExportStateModel? export) {
    var overlay = widget.tab.tools.buildOverlay();
    if (export?.scope == ExportScope.window) {
      return OverlayModel(showCrosshair: overlay.showCrosshair);
    }
    if (pending.isNotEmpty) {
      overlay = overlay.copyWith(
        highlightedIds: [...overlay.highlightedIds, ...pending],
      );
    }
    return overlay;
  }

  (Vec2, Vec2)? _exportFrame(ExportStateModel? export) {
    if (export?.scope != ExportScope.window) return null;
    final live = _windowInput.preview;
    if (live != null) return live;
    final box = export?.window;
    if (box == null) return null;
    return (Vec2(box.minX, box.minY), Vec2(box.maxX, box.maxY));
  }

  Widget _buildView(
    BuildContext context,
    List<int> pending,
    bool assistantBusy, {
    required bool showGrid,
    required Set<String>? isolatedLayers,
    required ExportStateModel? export,
    required bool pickingBbox,
    required List<double>? hoverFrame,
  }) {
    final tokens = context.tokens;
    final plotting = export != null;
    final markingRegion = export?.scope == ExportScope.window;
    if (!markingRegion) _windowInput.abandon();
    final pickingRegion = pickingBbox && !markingRegion;
    if (!pickingRegion) _bboxInput.abandon();
    final tab = widget.tab;
    final editingEntity = _editingOriginal;
    return Focus(
      onKeyEvent: (node, event) {
        if (event is! KeyDownEvent) return KeyEventResult.ignored;
        if (event.logicalKey == LogicalKeyboardKey.escape) {
          if (_editingTextId != null) {
            _cancelTextEdit();
            return KeyEventResult.handled;
          }
          widget.workspace.cancelActive();
          return KeyEventResult.handled;
        }
        if (assistantBusy) return KeyEventResult.ignored;
        if (tab.tools.showDynamicInput &&
            DynamicInputHud.isTypeInCharacter(event.character)) {
          final hud = _dynHudKey.currentState;
          if (hud != null && !hud.hasFieldFocus) {
            hud.takeTyping(event.character!);
            return KeyEventResult.handled;
          }
        }
        return tab.tools.handleKey(event.logicalKey)
            ? KeyEventResult.handled
            : KeyEventResult.ignored;
      },
      child: Listener(
        onPointerDown: (_) {
          if (_editingTextId != null) return;
          if (tab.tools.showDynamicInput) return;
          widget.commandLineFocus.requestFocus();
        },
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            CadCanvas(
              key: _canvasKey,
              document: tab.document,
              controller: tab.viewport,
              inputHandler: assistantBusy
                  ? null
                  : (markingRegion
                        ? _windowInput
                        : pickingRegion
                        ? _bboxInput
                        : tab.tools),
              readOverlay: () => _readOverlay(pending, export),
              onInput: _onCanvasInput,
              background: plotting
                  ? AciPalette.light.background
                  : tokens.canvas,
              palette: plotting
                  ? AciPalette.light
                  : (tokens.isDark ? AciPalette.dark : AciPalette.light),
              showGrid: plotting ? false : showGrid,
              onContextMenu: assistantBusy ? null : _openContextMenu,
              onDoubleClick: assistantBusy ? null : _onDoubleClick,
              onlyLayers: export == null
                  ? isolatedLayers
                  : {
                      for (final layer in tab.document.layers.values)
                        if (tab.document.isLayerVisible(layer.name)) layer.name,
                    },
              plotPreview: plotting,
              renderer: tab.renderer,
              shxFonts: widget.workspace.shxFontsFor(tab.session),
            ),
            Positioned.fill(
              child: Stack(
                children: [
                  if (hoverFrame != null && hoverFrame.length == 4)
                    IgnorePointer(
                      key: const Key('canvas-bbox-hover'),
                      child: ListenableBuilder(
                        listenable: tab.viewport,
                        builder: (context, _) {
                          final view = tab.viewport.viewport;
                          return CustomPaint(
                            painter: _ExportFramePainter(
                              from: view.toScreen(
                                Vec2(hoverFrame[0], hoverFrame[1]),
                              ),
                              to: view.toScreen(
                                Vec2(hoverFrame[2], hoverFrame[3]),
                              ),
                              color: tokens.accent,
                              fill: true,
                            ),
                            child: const SizedBox.expand(),
                          );
                        },
                      ),
                    ),
                  if (pickingRegion)
                    IgnorePointer(
                      child: ListenableBuilder(
                        listenable: Listenable.merge([
                          tab.viewport,
                          _bboxInput,
                        ]),
                        builder: (context, _) {
                          final frame = _bboxInput.preview;
                          if (frame == null) return const SizedBox.shrink();
                          final view = tab.viewport.viewport;
                          return CustomPaint(
                            painter: _ExportFramePainter(
                              from: view.toScreen(frame.$1),
                              to: view.toScreen(frame.$2),
                              color: tokens.accent,
                            ),
                            child: const SizedBox.expand(),
                          );
                        },
                      ),
                    ),
                  if (markingRegion)
                    IgnorePointer(
                      child: ListenableBuilder(
                        listenable: Listenable.merge([
                          tab.viewport,
                          _windowInput,
                        ]),
                        builder: (context, _) {
                          final frame = _exportFrame(export);
                          if (frame == null) return const SizedBox.shrink();
                          final view = tab.viewport.viewport;
                          return CustomPaint(
                            painter: _ExportFramePainter(
                              from: view.toScreen(frame.$1),
                              to: view.toScreen(frame.$2),
                              color: tokens.accent,
                            ),
                            child: const SizedBox.expand(),
                          );
                        },
                      ),
                    ),
                  if (_dynamicShown)
                    _DynamicInputPrompt(
                      tools: tab.tools,
                      hudKey: _dynHudKey,
                      viewport: tab.viewport,
                      distanceFocus: _dynDistanceFocus,
                      angleFocus: _dynAngleFocus,
                    ),
                  if (editingEntity != null)
                    ListenableBuilder(
                      listenable: tab.viewport,
                      builder: (context, _) => TextEditOverlay(
                        entity: editingEntity,
                        document: tab.document,
                        viewport: tab.viewport.viewport,
                        styleNames: [...tab.document.textStyles.keys],
                        anchor: _editingAnchor,
                        onCommit: _commitTextEdit,
                        onPreview: _previewTextEdit,
                        onCancel: _cancelTextEdit,
                      ),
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

/// Command strip, notices, and the empty-drawing hint.
///
/// These belong to the visible viewport, the center column between the side
/// panes. The canvas is full-bleed under those panes, so centering on the
/// canvas misses the drawing the user can see.
class CanvasViewportChrome extends ConsumerWidget {
  const CanvasViewportChrome({
    super.key,
    required this.workspace,
    this.onStopAssistant,
  });

  final Workspace workspace;

  /// Stops the in-flight assistant turn from the notice banner.
  final VoidCallback? onStopAssistant;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessionId = ref.watch(
      workspaceNotifierProvider.select((s) => s.activeSessionId),
    );
    final tab = workspace.active;
    if (sessionId == null || tab == null || tab.isStartPage) {
      return const SizedBox.shrink();
    }
    return Stack(
      children: [
        _MaybeEmptyHint(tab: tab),
        _CanvasPromptHost(
          key: ValueKey(tab.session.id),
          workspace: workspace,
          tab: tab,
        ),
        _CanvasNoticeHost(
          workspace: workspace,
          tab: tab,
          onStopAssistant: onStopAssistant,
        ),
      ],
    );
  }
}

/// Hides the command strip while the cursor HUD is up.
///
/// [ToolController] notifies on every pointer move. This listens and rebuilds
/// only when [ToolController.showDynamicInput] flips, so a drag does not
/// rebuild the strip or walk the drawing.
class _CanvasPromptHost extends StatefulWidget {
  const _CanvasPromptHost({
    super.key,
    required this.workspace,
    required this.tab,
  });

  final Workspace workspace;
  final DocumentTab tab;

  @override
  State<_CanvasPromptHost> createState() => _CanvasPromptHostState();
}

class _CanvasPromptHostState extends State<_CanvasPromptHost> {
  bool _dynamicShown = false;

  ToolController get _tools => widget.tab.tools;

  @override
  void initState() {
    super.initState();
    _dynamicShown = _tools.showDynamicInput;
    _tools.addListener(_onTools);
  }

  @override
  void didUpdateWidget(_CanvasPromptHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tab.tools == widget.tab.tools) return;
    oldWidget.tab.tools.removeListener(_onTools);
    _dynamicShown = _tools.showDynamicInput;
    _tools.addListener(_onTools);
  }

  @override
  void dispose() {
    _tools.removeListener(_onTools);
    super.dispose();
  }

  void _onTools() {
    final show = _tools.showDynamicInput;
    if (show == _dynamicShown || !mounted) return;
    setState(() => _dynamicShown = show);
  }

  @override
  Widget build(BuildContext context) {
    if (_dynamicShown) return const SizedBox.shrink();
    return _CanvasPromptHud(
      workspace: widget.workspace,
      onKeyword: (keyword) {
        final remaining = widget.workspace.commandLine.submit(keyword);
        if (remaining != null) {
          widget.workspace.submitCommandLine(remaining);
        }
      },
      onCancel: widget.workspace.cancelActive,
    );
  }
}

class _CanvasNoticeHost extends ConsumerWidget {
  const _CanvasNoticeHost({
    required this.workspace,
    required this.tab,
    this.onStopAssistant,
  });

  final Workspace workspace;
  final DocumentTab tab;
  final VoidCallback? onStopAssistant;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(
      documentTabNotifierProvider(tab.session.id).select((s) => s.contentEpoch),
    );
    final assistantBusy = ref.watch(
      workspaceNotifierProvider.select((s) => s.assistantBusy),
    );
    var hiddenCount = 0;
    for (final entity in tab.document.activeEntities) {
      if (!entity.props.visible) hiddenCount += 1;
    }
    var hiddenLayers = 0;
    for (final layer in tab.document.layers.values) {
      if (!layer.visible) hiddenLayers += 1;
    }
    final currentLayer = tab.document.layer(tab.document.currentLayer);
    final editedName = tab.document.editedBlockName;
    return _canvasNotice(
          context,
          workspace: workspace,
          onStopAssistant: onStopAssistant,
          assistantBusy: assistantBusy,
          hiddenCount: hiddenCount,
          hiddenLayers: hiddenLayers,
          currentLayer: currentLayer,
          editedBlock: editedName,
          editingXref:
              editedName != null &&
              (tab.document.blocks[editedName]?.isXref ?? false),
        ) ??
        const SizedBox.shrink();
  }
}

/// One floating strip: assistant first, then block editing, then hidden
/// objects, off layers, then a locked current layer. Overlay so it does not
/// shift the drawing.
Widget? _canvasNotice(
  BuildContext context, {
  required Workspace workspace,
  required VoidCallback? onStopAssistant,
  required bool assistantBusy,
  required int hiddenCount,
  required int hiddenLayers,
  required LayerDef? currentLayer,
  required String? editedBlock,
  required bool editingXref,
}) {
  final l10n = context.l10n;
  if (assistantBusy) {
    return _CanvasNoticeBanner(
      cardKey: const Key('canvas-assistant-busy'),
      icon: Icons.auto_awesome_outlined,
      message: l10n.assistant_canvas_locked,
      action: onStopAssistant == null ? null : l10n.stop,
      onAction: onStopAssistant,
    );
  }
  if (editedBlock != null) {
    return _CanvasNoticeBanner(
      cardKey: const Key('canvas-block-edit'),
      icon: Icons.widgets_outlined,
      message: editingXref
          ? l10n.editing_xref_block(editedBlock)
          : l10n.editing_block(editedBlock),
      action: l10n.close,
      onAction: () => workspace.run('block.close'),
    );
  }
  if (hiddenCount > 0) {
    return _CanvasNoticeBanner(
      cardKey: const Key('canvas-objects-hidden'),
      icon: Icons.visibility_off_outlined,
      message: hiddenCount == 1
          ? l10n.one_object_hidden
          : l10n.many_objects_hidden(hiddenCount),
      action: l10n.show_all,
      onAction: () => workspace.run('view.unisolateObjects'),
    );
  }
  if (hiddenLayers > 0) {
    return _CanvasNoticeBanner(
      cardKey: const Key('canvas-layers-off'),
      icon: Icons.layers_outlined,
      message: hiddenLayers == 1
          ? l10n.one_layer_off
          : l10n.many_layers_off(hiddenLayers),
      action: l10n.show_all_layers,
      onAction: () => workspace.run('layer.showAll'),
    );
  }
  if (currentLayer != null && currentLayer.locked) {
    return _CanvasNoticeBanner(
      cardKey: const Key('canvas-layer-locked'),
      icon: Icons.lock_outline,
      message: l10n.current_layer_locked(currentLayer.name),
      action: l10n.unlock,
      onAction: () =>
          workspace.run('layer.toggleLock', args: {'name': currentLayer.name}),
    );
  }
  return null;
}

/// Floats in the viewport so showing it does not shift the drawing.
class _CanvasNoticeBanner extends StatelessWidget {
  const _CanvasNoticeBanner({
    required this.cardKey,
    required this.icon,
    required this.message,
    this.action,
    this.onAction,
  });

  final Key cardKey;
  final IconData icon;
  final String message;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return _CanvasTopCard(
      cardKey: cardKey,
      borderColor: tokens.warning.withValues(alpha: 0.5),
      child: Row(
        children: [
          Icon(icon, size: FanCadTokens.iconMedium, color: tokens.warning),
          const SizedBox(width: FanCadTokens.space2),
          Expanded(
            child: Text(
              message,
              style: tokens.bodyStyle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (action case final label? when onAction != null)
            Padding(
              padding: const EdgeInsets.only(left: FanCadTokens.space1),
              child: PromptKeywordChip(
                label: label,
                muted: true,
                onPressed: onAction!,
              ),
            ),
        ],
      ),
    );
  }
}

/// Shared chrome for the floating strip at the top of the drawing.
class _CanvasTopCard extends StatelessWidget {
  const _CanvasTopCard({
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

/// Keeps the current prompt in the drawing, so a LINE or MOVE does not depend
/// on the user looking down at the command line.
class _CanvasPromptHud extends ConsumerWidget {
  const _CanvasPromptHud({
    required this.workspace,
    required this.onKeyword,
    required this.onCancel,
  });

  final Workspace workspace;
  final ValueChanged<String> onKeyword;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final promptState = ref.watch(
      commandLineNotifierProvider.select((s) => (s.prompt, s.status)),
    );
    final running = ref.watch(
      workspaceNotifierProvider.select((s) => s.runningCommand),
    );
    final export = ref.watch(
      workspaceNotifierProvider.select((state) {
        final session = state.active;
        if (session == null || !session.export.open) return null;
        return session.export;
      }),
    );
    final pickingBbox = ref.watch(
      assistantNotifierProvider.select((state) => state.pickingBbox),
    );
    final promptModel = promptState.$1;
    if (pickingBbox && running == null && promptModel == null) {
      return _CanvasTopCard(
        cardKey: const Key('canvas-bbox-prompt'),
        borderColor: tokens.borderStrong,
        child: Row(
          children: [
            Icon(
              Icons.crop_free,
              size: FanCadTokens.iconMedium,
              color: tokens.accent,
            ),
            const SizedBox(width: FanCadTokens.space2),
            Expanded(
              child: Text(
                context.l10n.assistant_pick_bbox_prompt,
                style: tokens.bodyStyle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: FanCadTokens.space1),
              child: PromptKeywordChip(
                label: context.l10n.cancel,
                muted: true,
                onPressed: () =>
                    ref.read(assistantNotifierProvider.notifier).stopBboxPick(),
              ),
            ),
          ],
        ),
      );
    }
    if (running == null && promptModel == null) {
      if (export == null) return const SizedBox.shrink();
      return _exportStatus(context, export);
    }
    final prompt = promptModel?.message ?? promptState.$2;
    if (prompt.isEmpty) return const SizedBox.shrink();
    final keywords = promptModel?.keywords ?? const <String>[];
    final title = running == null
        ? null
        : workspace.commands.find(running)?.title;

    return _CanvasTopCard(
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
          if (title != null) ...[
            Text(
              title,
              style: tokens.labelStyle.copyWith(
                color: tokens.accent,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: FanCadTokens.space2),
          ],
          Expanded(
            child: Text(
              prompt,
              style: tokens.bodyStyle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          for (final keyword in keywords)
            Padding(
              padding: const EdgeInsets.only(left: FanCadTokens.space1),
              child: PromptKeywordChip(
                label: keyword,
                onPressed: () => onKeyword(keyword),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(left: FanCadTokens.space1),
            child: PromptKeywordChip(
              label: context.l10n.cancel,
              muted: true,
              onPressed: onCancel,
            ),
          ),
        ],
      ),
    );
  }

  Widget _exportStatus(BuildContext context, ExportStateModel export) {
    final tokens = context.tokens;
    final l10n = context.l10n;
    final scope = switch (export.scope) {
      ExportScope.extents => l10n.export_scope_extents,
      ExportScope.view => l10n.export_scope_view,
      ExportScope.window => l10n.export_scope_window,
      ExportScope.selection => l10n.export_scope_selection,
    };
    return _CanvasTopCard(
      cardKey: const Key('canvas-export-status'),
      borderColor: tokens.borderStrong,
      child: Row(
        children: [
          Icon(
            Icons.download_outlined,
            size: FanCadTokens.iconMedium,
            color: tokens.accent,
          ),
          const SizedBox(width: FanCadTokens.space2),
          Text(
            l10n.export_menu,
            style: tokens.labelStyle.copyWith(
              color: tokens.accent,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: FanCadTokens.space2),
          Expanded(
            child: Text(
              l10n.export_status_detail(export.format.label, scope),
              style: tokens.bodyStyle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: FanCadTokens.space1),
            child: PromptKeywordChip(
              key: const Key('export-commit'),
              label: l10n.export_menu,
              filled: true,
              onPressed: () =>
                  unawaited(commitExport(context, workspace, export)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: FanCadTokens.space1),
            child: PromptKeywordChip(
              label: l10n.cancel,
              muted: true,
              onPressed: workspace.endExport,
            ),
          ),
        ],
      ),
    );
  }
}

/// Prompt label for the cursor HUD. The distance fields follow the viewport
/// controller; this only rebuilds when the prompt text changes.
class _DynamicInputPrompt extends ConsumerWidget {
  const _DynamicInputPrompt({
    required this.tools,
    required this.hudKey,
    required this.viewport,
    required this.distanceFocus,
    required this.angleFocus,
  });

  final ToolController tools;
  final GlobalKey<DynamicInputHudState> hudKey;
  final ViewportController viewport;
  final FocusNode distanceFocus;
  final FocusNode angleFocus;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final promptState = ref.watch(
      commandLineNotifierProvider.select((s) => (s.prompt, s.status)),
    );
    final message = promptState.$1?.message ?? '';
    final status = promptState.$2;
    final toolPrompt = tools.activeTool?.promptText ?? '';
    final prompt = message.isNotEmpty
        ? message
        : (status.isNotEmpty ? status : toolPrompt);
    return DynamicInputHud(
      key: hudKey,
      tools: tools,
      viewport: viewport.viewport,
      camera: viewport,
      prompt: prompt,
      distanceFocus: distanceFocus,
      angleFocus: angleFocus,
    );
  }
}

class _MaybeEmptyHint extends ConsumerWidget {
  const _MaybeEmptyHint({required this.tab});

  final DocumentTab tab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(
      documentTabNotifierProvider(tab.session.id).select((s) => s.contentEpoch),
    );
    final assistantBusy = ref.watch(
      workspaceNotifierProvider.select((s) => s.assistantBusy),
    );
    final awaiting = ref.watch(
      commandLineNotifierProvider.select((s) => s.prompt != null),
    );
    if (tab.document.entityCount != 0 || assistantBusy || awaiting) {
      return const SizedBox.shrink();
    }
    return const _EmptyDrawingHint();
  }
}

class _EmptyDrawingHint extends StatelessWidget {
  const _EmptyDrawingHint();

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return IgnorePointer(
      child: Align(
        alignment: Alignment.center,
        child: ConstrainedBox(
          key: const Key('canvas-empty-hint'),
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                context.l10n.empty_drawing_title,
                style: tokens.dialogTitleStyle,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: FanCadTokens.space1),
              Text(
                context.l10n.empty_drawing_hint,
                style: tokens.labelStyle,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Records one dragged rectangle while the export scope is a marked region.
class _ExportWindowInput extends ChangeNotifier implements CanvasInputHandler {
  _ExportWindowInput({required this.onCommit});

  final void Function(double minX, double minY, double maxX, double maxY)
  onCommit;

  Vec2? _start;
  Vec2? _current;

  (Vec2, Vec2)? get preview {
    final start = _start;
    final current = _current;
    if (start == null || current == null) return null;
    return (start, current);
  }

  void abandon() {
    _start = null;
    _current = null;
  }

  @override
  void onPointerExit() {}

  @override
  bool get isPrompting => false;

  @override
  Vec2? get hoverPoint => null;

  /// This pick only follows the pointer to draw a window frame. The tool
  /// overlay cursor belongs to the previous tool, so leave the system pointer
  /// alone instead of freezing a crosshair at that stale position.
  @override
  bool get tracksOverlayCursor => false;

  @override
  bool onPointerDown(Vec2 world, PointerDownEvent event) {
    if (event.buttons & kPrimaryMouseButton == 0) return false;
    _start = world;
    _current = world;
    notifyListeners();
    return true;
  }

  @override
  bool onPointerMove(Vec2 world, PointerEvent event) {
    if (_start == null) return false;
    _current = world;
    notifyListeners();
    return true;
  }

  @override
  bool onPointerUp(Vec2 world, PointerUpEvent event) {
    final start = _start;
    _start = null;
    _current = null;
    notifyListeners();
    if (start == null) return false;
    final minX = math.min(start.x, world.x);
    final minY = math.min(start.y, world.y);
    final maxX = math.max(start.x, world.x);
    final maxY = math.max(start.y, world.y);
    if (maxX - minX <= 1e-9 || maxY - minY <= 1e-9) return true;
    onCommit(minX, minY, maxX, maxY);
    return true;
  }
}

class _ExportFramePainter extends CustomPainter {
  const _ExportFramePainter({
    required this.from,
    required this.to,
    required this.color,
    this.fill = false,
  });

  final Offset from;
  final Offset to;
  final Color color;
  final bool fill;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromPoints(from, to);
    if (fill) {
      canvas.drawRect(rect, Paint()..color = color.withValues(alpha: 0.16));
    }
    canvas.drawRect(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = fill ? 1.5 : 1
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _ExportFramePainter oldDelegate) =>
      oldDelegate.from != from ||
      oldDelegate.to != to ||
      oldDelegate.color != color ||
      oldDelegate.fill != fill;
}
