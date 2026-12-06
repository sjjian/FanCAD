import 'dart:async';
import 'dart:math' as math;

import 'package:fancad_command/fancad_command.dart';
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
import '../../services/command/command_runtime.dart';
import '../../services/command/prompt_view.dart';
import '../../services/command_line.dart';
import '../../services/shx_fonts.dart';
import '../../services/workspace.dart';
import '../command_line/command_guide_hud.dart';
import '../command_line/command_key_router.dart';
import '../command_line/command_line.dart';
import '../command_line/dynamic_input_hud.dart';
import '../widgets/tokens.dart';
import '../widgets/widgets.dart';
import 'attdef_edit_overlay.dart';
import 'attribute_edit_overlay.dart';
import 'export_panel.dart';
import 'hatch_edit_overlay.dart';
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
  final FocusNode _canvasFocus = FocusNode(debugLabel: 'canvas');
  int? _editingTextId;
  Vec2? _editingAnchor;
  CadEntity? _editingOriginal;
  CadEntity? _editingBlockLabel;
  AttdefEntity? _editingAttdef;
  String? _editingAttdefBlock;
  InsertEntity? _editingInsert;
  HatchEntity? _editingHatch;
  StreamSubscription<int>? _textEditRequests;
  StreamSubscription<int>? _attributeEditRequests;
  StreamSubscription<int>? _hatchEditRequests;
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
    _textEditRequests = widget.workspace.textEditRequests.listen(
      _openTextEditRequest,
    );
    _attributeEditRequests = widget.workspace.attributeEditRequests.listen(
      _openAttributeEditRequest,
    );
    _hatchEditRequests = widget.workspace.hatchEditRequests.listen(
      _openHatchEditRequest,
    );
  }

  @override
  void didUpdateWidget(DocumentView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workspace != widget.workspace) {
      _textEditRequests?.cancel();
      _textEditRequests = widget.workspace.textEditRequests.listen(
        _openTextEditRequest,
      );
      _attributeEditRequests?.cancel();
      _attributeEditRequests = widget.workspace.attributeEditRequests.listen(
        _openAttributeEditRequest,
      );
      _hatchEditRequests?.cancel();
      _hatchEditRequests = widget.workspace.hatchEditRequests.listen(
        _openHatchEditRequest,
      );
    }
    if (oldWidget.tab != widget.tab) {
      _restoreEditingOriginal(tab: oldWidget.tab, notify: true);
      _restoreEditingHatch(tab: oldWidget.tab, notify: true);
      oldWidget.tab.onGeometryInvalidated = null;
      oldWidget.tab.tools.onHudTypeIn = null;
      _editingTextId = null;
      _editingAnchor = null;
      _editingOriginal = null;
      _editingBlockLabel = null;
      _editingAttdef = null;
      _editingAttdefBlock = null;
      _editingInsert = null;
      _editingHatch = null;
      _bind(widget.tab);
    }
  }

  @override
  void dispose() {
    _textEditRequests?.cancel();
    _attributeEditRequests?.cancel();
    _hatchEditRequests?.cancel();
    _windowInput.dispose();
    _restoreEditingOriginal(notify: false);
    _restoreEditingHatch(notify: false);
    widget.tab.onGeometryInvalidated = null;
    widget.tab.tools.onHudTypeIn = null;
    _dynDistanceFocus.dispose();
    _dynAngleFocus.dispose();
    _canvasFocus.dispose();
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

  /// Double-click only edits an object. Layout and model space behave the
  /// same: text opens a form card parked at the click, a block reference with
  /// editable attributes opens the attribute window, and a hatch opens its
  /// pattern window. Empty space and plain geometry do nothing, so a
  /// double-click never switches viewports; VPMAX and VPMIN stay explicit
  /// commands.
  void _onDoubleClick(Offset local) {
    final tab = widget.tab;
    final world = tab.viewport.viewport.toWorld(local);
    final hit = tab.renderer.picker.pickTopmost(
      tab.document,
      tab.viewport.viewport,
      world,
    );
    final commandRunning =
        ref.read(commandRuntimeProvider).runningFor(tab.session.id) != null;
    final target = canvasTextEditTarget(
      document: tab.document,
      entityId: hit?.entityId,
      commandRunning: commandRunning,
    );
    if (target != null) {
      _beginTextEdit(target, anchor: world);
      return;
    }
    final insert = canvasAttributeEditTarget(
      document: tab.document,
      entityId: hit?.entityId,
      commandRunning: commandRunning,
    );
    if (insert != null) {
      _beginAttributeEdit(insert, anchor: world);
      return;
    }
    final hatch = canvasHatchEditTarget(
      document: tab.document,
      entityId: hit?.entityId,
      commandRunning: commandRunning,
    );
    if (hatch != null) {
      _beginHatchEdit(hatch, anchor: world);
      return;
    }
    final hitEntity = hit == null ? null : tab.document.entity(hit.entityId);
    if (hitEntity != null &&
        !tab.document.isLayerEditable(hitEntity.props.layer)) {
      // A locked object is selectable but has no editor.
      return;
    }
  }

  /// Opens the attribute window parked at the canvas point, the same window
  /// the header pencil and the context menu use.
  void _beginAttributeEdit(InsertEntity insert, {Vec2? anchor}) {
    final tab = widget.tab;
    _restoreEditingHatch(notify: true);
    tab.selection.replace([insert.id]);
    setState(() {
      _editingInsert = insert;
      _editingAnchor = anchor;
      _editingTextId = null;
      _editingOriginal = null;
      _editingBlockLabel = null;
      _editingAttdef = null;
      _editingAttdefBlock = null;
      _editingHatch = null;
    });
  }

  void _cancelAttributeEdit() {
    if (_editingInsert == null) return;
    setState(() {
      _editingInsert = null;
      _editingAnchor = null;
    });
  }

  Future<void> _commitAttributeEdit(Map<String, String> values) async {
    final insert = _editingInsert;
    if (insert == null) return;
    _cancelAttributeEdit();
    if (values.isEmpty) return;
    await widget.workspace.run(
      'edit.attedit',
      args: {
        'ids': [insert.id],
        'values': values,
      },
    );
  }

  /// Saves the attribute edits, then opens the block they belong to.
  Future<void> _editBlockFromAttributes(Map<String, String> values) async {
    final insert = _editingInsert;
    if (insert == null) return;
    final name = insert.blockName;
    await _commitAttributeEdit(values);
    if (!mounted) return;
    await widget.workspace.run('block.edit', args: {'name': name});
  }

  void _beginHatchEdit(HatchEntity hatch, {Vec2? anchor}) {
    final tab = widget.tab;
    if (_editingHatch?.id != hatch.id) _restoreEditingHatch(notify: true);
    if (_editingTextId != null || _editingAttdef != null) {
      _restoreEditingOriginal(notify: true);
    }
    tab.selection.replace([hatch.id]);
    setState(() {
      _editingHatch = hatch;
      _editingAnchor = anchor;
      _editingTextId = null;
      _editingOriginal = null;
      _editingBlockLabel = null;
      _editingAttdef = null;
      _editingAttdefBlock = null;
      _editingInsert = null;
    });
  }

  /// The hatch the editor would show for [commit], before it is saved.
  ///
  /// File hatches carry their resolved pattern lines; an explicit edit has to
  /// drop them or the new pattern values never reach the renderer.
  static HatchEntity _hatchPreview(
    HatchEntity original,
    HatchEditCommit commit,
  ) {
    final name = commit.patternName.toUpperCase();
    return original.copyWith(
      patternName: name,
      solid: name == 'SOLID',
      patternScale: commit.scale,
      patternAngle: commit.angleDegrees * math.pi / 180,
      patternLines: const [],
    );
  }

  void _previewHatchEdit(HatchEditCommit commit) {
    final original = _editingHatch;
    if (original == null) return;
    final document = widget.tab.document;
    if (document.entity(original.id) == null) return;
    document.replaceEntity(_hatchPreview(original, commit));
    widget.tab.session.notifyExternalChange(
      DocumentChange(modified: [original.id]),
    );
  }

  void _cancelHatchEdit() {
    if (_editingHatch == null) return;
    _restoreEditingHatch(notify: true);
    setState(() {
      _editingHatch = null;
      _editingAnchor = null;
    });
  }

  /// Puts the original hatch back when a live preview is still on the canvas.
  void _restoreEditingHatch({DocumentTab? tab, required bool notify}) {
    final original = _editingHatch;
    if (original == null) return;
    final owner = tab ?? widget.tab;
    final document = owner.document;
    final current = document.entity(original.id);
    if (current == null || identical(current, original)) return;
    document.replaceEntity(original);
    if (notify) {
      owner.session.notifyExternalChange(
        DocumentChange(modified: [original.id]),
      );
    }
  }

  /// Records one history step from the hatch as it was opened to [commit].
  void _commitHatchEdit(HatchEditCommit commit) {
    final original = _editingHatch;
    if (original == null) return;
    final preview = _hatchPreview(original, commit);
    final document = widget.tab.document;
    if (document.entity(original.id) == null) {
      _cancelHatchEdit();
      return;
    }
    final patternChanged =
        preview.patternName != original.patternName.toUpperCase();
    final solidChanged = preview.solid != original.solid;
    final scaleChanged =
        (preview.patternScale - original.patternScale).abs() > 1e-9;
    final angleChanged =
        (preview.patternAngle - original.patternAngle).abs() > 1e-9;
    if (!patternChanged && !solidChanged && !scaleChanged && !angleChanged) {
      // Every value came back to what it was; the preview may still be an
      // intermediate value, so put the original back before closing.
      _restoreEditingHatch(notify: true);
      setState(() {
        _editingHatch = null;
        _editingAnchor = null;
      });
      return;
    }
    setState(() {
      _editingHatch = null;
      _editingAnchor = null;
    });
    widget.tab.session.edit('Hatch Edit', (transaction) {
      transaction.applyRaw(ModifyEntityPatch(before: original, after: preview));
    });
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

  static bool _isCommandCharacter(String? character) {
    if (character == null || character.isEmpty || character == ' ') {
      return false;
    }
    if (HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed ||
        HardwareKeyboard.instance.isAltPressed) {
      return false;
    }
    return character.runes.every((rune) => rune >= 32);
  }

  /// Opens the text editor from a property row, without a click point.
  ///
  /// The overlay falls back to the entity's own text placement when the anchor
  /// is null, so the window still opens next to the object.
  void _openTextEditRequest(int entityId) {
    final tab = widget.tab;
    if (tab.isStartPage || tab.isOpeningShell) return;
    if (!identical(widget.workspace.active, tab)) return;
    if (ref.read(commandRuntimeProvider).runningFor(tab.session.id) != null) {
      return;
    }
    final entity = tab.document.entity(entityId);
    if (entity == null || !isTextEditTarget(entity)) return;
    if (!tab.document.isLayerEditable(entity.props.layer)) return;
    if (_editingTextId == entityId || _editingAttdef?.id == entityId) return;
    _beginTextEdit(entity);
  }

  /// Opens the same attribute window a canvas double-click uses.
  void _openAttributeEditRequest(int entityId) {
    final tab = widget.tab;
    if (tab.isStartPage || tab.isOpeningShell) return;
    if (!identical(widget.workspace.active, tab)) return;
    final running =
        ref.read(commandRuntimeProvider).runningFor(tab.session.id) != null;
    final insert = canvasAttributeEditTarget(
      document: tab.document,
      entityId: entityId,
      commandRunning: running,
    );
    if (insert == null) return;
    if (_editingInsert?.id == insert.id) return;
    _beginAttributeEdit(insert);
  }

  /// Opens the hatch pattern window from a property row or a double-click.
  void _openHatchEditRequest(int entityId) {
    final tab = widget.tab;
    if (tab.isStartPage || tab.isOpeningShell) return;
    if (!identical(widget.workspace.active, tab)) return;
    final running =
        ref.read(commandRuntimeProvider).runningFor(tab.session.id) != null;
    final hatch = canvasHatchEditTarget(
      document: tab.document,
      entityId: entityId,
      commandRunning: running,
    );
    if (hatch == null) return;
    if (_editingHatch?.id == hatch.id) return;
    _beginHatchEdit(hatch);
  }

  void _beginTextEdit(CadEntity target, {Vec2? anchor}) {
    final tab = widget.tab;
    _restoreEditingHatch(notify: true);
    tab.selection.replace([target.id]);
    if (target is AttdefEntity) {
      setState(() {
        _editingAttdef = target;
        _editingAttdefBlock = tab.document.editedBlockName;
        _editingAnchor = anchor;
        _editingTextId = null;
        _editingOriginal = null;
        _editingBlockLabel = null;
        _editingInsert = null;
        _editingHatch = null;
      });
      return;
    }
    setState(() {
      _editingAttdef = null;
      _editingAttdefBlock = null;
      _editingTextId = target.id;
      _editingAnchor = anchor;
      _editingOriginal = target;
      _editingBlockLabel = target is DimensionEntity
          ? dimensionBlockLabel(tab.document, target)
          : null;
      _editingInsert = null;
      _editingHatch = null;
    });
  }

  void _cancelAttdefEdit() {
    if (_editingAttdef == null) return;
    setState(() {
      _editingAttdef = null;
      _editingAttdefBlock = null;
      _editingAnchor = null;
    });
  }

  Future<String?> _commitAttdefEdit(AttdefEditCommit commit) async {
    final original = _editingAttdef;
    if (original == null) return null;
    final result = await widget.workspace.run(
      'edit.attdef',
      args: {
        'ids': [original.id],
        'tag': commit.tag,
        'prompt': commit.prompt,
        'default': commit.defaultValue,
        if (commit.height != null) 'height': commit.height,
        if (commit.rotationDegrees != null) 'rotation': commit.rotationDegrees,
        if (commit.styleName != null) 'style': commit.styleName,
        if (commit.justify != null) 'justify': commit.justify,
        if (commit.widthFactor != null) 'widthFactor': commit.widthFactor,
        if (commit.obliqueDegrees != null) 'oblique': commit.obliqueDegrees,
        if (commit.color != null) 'color': cadColorToJson(commit.color!),
        'invisible': commit.invisible,
        'constant': commit.constant,
        'verify': commit.verify,
        'preset': commit.preset,
      },
    );
    if (!mounted) return null;
    if (!result.isOk) {
      return result.message.isEmpty
          ? 'Could not edit the attribute definition.'
          : result.message;
    }
    setState(() {
      _editingAttdef = null;
      _editingAttdefBlock = null;
      _editingAnchor = null;
    });
    return null;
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

  /// A click, not a drag. The canvas reports the release only after it
  /// decides the gesture was not a pan, so the menu can open immediately.
  void _openContextMenu(Offset local) {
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
    // The menu follows the same all-or-nothing rule as the properties
    // panel: one locked object makes the destructive entries read-only.
    final selectionEditable =
        !selected ||
        tab.selection.ids.every((id) {
          final entity = tab.document.entity(id);
          return entity == null ||
              tab.document.isLayerEditable(entity.props.layer);
        });
    Widget lockMark() => Tooltip(
      message: l10n.layer_locked_hint,
      child: Icon(
        Icons.lock_outline,
        size: FanCadTokens.iconSmall,
        color: context.tokens.textFaint,
      ),
    );
    final running = ref.read(commandRuntimeProvider).runningFor(tab.session.id);
    ObjectEditor? editEditor;
    int? editEntityId;
    if (running == null && tab.selection.ids.length == 1) {
      final id = tab.selection.ids.first;
      final entity = tab.document.entity(id);
      if (entity != null) {
        editEditor = objectEditorFor(entity, document: tab.document);
        if (editEditor != null) editEntityId = id;
      }
    }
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
          if (editEditor != null)
            fanCadMenuItem(
              context,
              key: const Key('canvas-edit-object'),
              value: '__edit_object__',
              label: switch (editEditor) {
                ObjectEditor.text => l10n.command_edit_text_content,
                ObjectEditor.attdef => l10n.command_edit_attdef,
                ObjectEditor.attributes => l10n.command_edit_attedit,
                ObjectEditor.block => l10n.edit_block_reference,
                ObjectEditor.hatch => l10n.command_edit_hatch,
              },
              enabled: selectionEditable,
              trailing: selectionEditable ? null : lockMark(),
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
            key: const Key('canvas-erase'),
            value: 'edit.erase',
            label: l10n.erase,
            shortcut: 'E',
            enabled: selectionEditable,
            trailing: selectionEditable ? null : lockMark(),
          ),
          fanCadMenuItem(
            context,
            key: const Key('canvas-move'),
            value: 'edit.move',
            label: l10n.move,
            shortcut: 'M',
            enabled: selectionEditable,
            trailing: selectionEditable ? null : lockMark(),
          ),
          fanCadMenuItem(
            context,
            key: const Key('canvas-copy'),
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
            key: const Key('canvas-cut'),
            value: 'edit.cutClip',
            label: l10n.cut,
            shortcut: chord('edit.cutClip'),
            enabled: selectionEditable,
            trailing: selectionEditable ? null : lockMark(),
          ),
          fanCadMenuItem(
            context,
            value: 'view.isolateObjects',
            label: l10n.isolate,
            shortcut: chord('view.isolateObjects'),
          ),
          fanCadMenuItem(
            context,
            key: const Key('canvas-hide'),
            value: 'view.hideObjects',
            label: l10n.hide,
            shortcut: chord('view.hideObjects'),
            enabled: selectionEditable,
            trailing: selectionEditable ? null : lockMark(),
          ),
          fanCadMenuItem(context, value: 'select.none', label: l10n.deselect),
        ] else ...[
          fanCadMenuItem(context, value: 'select.all', label: l10n.select_all),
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
          label: hasHidden ? l10n.show_hidden_objects : l10n.no_hidden_objects,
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
      if (id == '__edit_object__') {
        final entityId = editEntityId;
        final editor = editEditor;
        if (entityId == null || editor == null) return;
        switch (editor) {
          case ObjectEditor.text:
          case ObjectEditor.attdef:
            widget.workspace.requestTextEdit(entityId);
          case ObjectEditor.attributes:
          case ObjectEditor.block:
            widget.workspace.requestAttributeEdit(entityId);
          case ObjectEditor.hatch:
            widget.workspace.requestHatchEdit(entityId);
        }
        return;
      }
      if (id == '__find__') {
        tab.textSearch.request();
        return;
      }
      if (id == '__add_to_chat__') {
        widget.onAddSelectionToChat?.call();
        return;
      }
      widget.workspace.run(id);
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
    if (activeId != null) {
      ref.listen(
        commandViewProvider(
          activeId,
        ).select((state) => state is CommandRunning ? state.commandId : null),
        (previous, next) {
          if (next != null) {
            ref.read(assistantNotifierProvider.notifier).stopBboxPick();
          }
        },
      );
    }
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
      key: const Key('canvas-focus'),
      focusNode: _canvasFocus,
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
        // A floating editor owns the keyboard: printable characters belong to
        // its fields, not to the command line.
        if (_editingTextId != null ||
            _editingAttdef != null ||
            _editingInsert != null ||
            _editingHatch != null) {
          return KeyEventResult.ignored;
        }
        if (assistantBusy) return KeyEventResult.ignored;
        final commandKey = CommandKeyRouter(
          widget.workspace,
        ).handleCanvasKey(event);
        if (commandKey == KeyEventResult.handled) return commandKey;
        if (tab.tools.showDynamicInput &&
            DynamicInputHud.isTypeInCharacter(event.character)) {
          final hud = _dynHudKey.currentState;
          if (hud != null && !hud.hasFieldFocus) {
            hud.takeTyping(event.character!);
            return KeyEventResult.handled;
          }
        }
        final character = event.character;
        if (_isCommandCharacter(character)) {
          // Keep the canvas usable with the mouse while preserving the CAD
          // habit of typing a verb without first clicking the command line.
          // Only the first character needs to be handed over; the field then
          // owns focus and receives the rest directly.
          widget.workspace.commandLine.offerInput(character!);
          widget.commandLineFocus.requestFocus();
          return KeyEventResult.handled;
        }
        return tab.tools.handleKey(event.logicalKey)
            ? KeyEventResult.handled
            : KeyEventResult.ignored;
      },
      child: Listener(
        onPointerDown: (_) {
          // A floating editor owns the keyboard while it is open: clicking its
          // fields must not hand focus back to the command line.
          if (_editingTextId != null ||
              _editingAttdef != null ||
              _editingInsert != null ||
              _editingHatch != null) {
            return;
          }
          if (tab.tools.showDynamicInput) return;
          _canvasFocus.requestFocus();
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
                      workspace: widget.workspace,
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
                  if (_editingAttdef case final attdef?)
                    ListenableBuilder(
                      listenable: tab.viewport,
                      builder: (context, _) {
                        final blockName = _editingAttdefBlock;
                        final otherTags = blockName == null
                            ? const <String>[]
                            : [
                                for (final def in tab.document.attdefsOf(
                                  blockName,
                                ))
                                  if (def.id != attdef.id) def.tag,
                              ];
                        return AttdefEditOverlay(
                          entity: attdef,
                          viewport: tab.viewport.viewport,
                          styleNames: [...tab.document.textStyles.keys],
                          otherTags: otherTags,
                          anchor: _editingAnchor,
                          onCommit: _commitAttdefEdit,
                          onCancel: _cancelAttdefEdit,
                        );
                      },
                    ),
                  if (_editingInsert case final insert?)
                    ListenableBuilder(
                      listenable: tab.viewport,
                      builder: (context, _) => AttributeEditOverlay(
                        key: ValueKey(insert.id),
                        entity: insert,
                        document: tab.document,
                        viewport: tab.viewport.viewport,
                        anchor: _editingAnchor,
                        onCommit: (values) =>
                            unawaited(_commitAttributeEdit(values)),
                        onEditBlock:
                            insertableBlock(tab.document, insert.blockName) ==
                                null
                            ? null
                            : (values) =>
                                  unawaited(_editBlockFromAttributes(values)),
                        onCancel: _cancelAttributeEdit,
                      ),
                    ),
                  if (_editingHatch case final hatch?)
                    ListenableBuilder(
                      listenable: tab.viewport,
                      builder: (context, _) => HatchEditOverlay(
                        key: ValueKey(hatch.id),
                        entity: hatch,
                        viewport: tab.viewport.viewport,
                        anchor: _editingAnchor,
                        onCommit: _commitHatchEdit,
                        onPreview: _previewHatchEdit,
                        onCancel: _cancelHatchEdit,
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
        _CanvasTopHost(
          key: ValueKey(tab.session.id),
          workspace: workspace,
          tab: tab,
          onStopAssistant: onStopAssistant,
        ),
      ],
    );
  }
}

/// One floating strip at the top of the drawing.
///
/// The command guide, a command result, a canvas warning and the export status
/// all want the same place, so this host picks exactly one. The order is the
/// active command, the bounding-box pick, a canvas mode (assistant busy, block
/// editing), a fresh result, the view warnings (locked layers, hidden
/// objects), then the export status. Stacking them let a warning cover the
/// result or the guide, which reads as a lost message.
///
/// [ToolController] notifies on every pointer move. This listens and rebuilds
/// only when [ToolController.showDynamicInput] flips, so a drag does not
/// rebuild the strip or walk the drawing.
class _CanvasTopHost extends ConsumerStatefulWidget {
  const _CanvasTopHost({
    super.key,
    required this.workspace,
    required this.tab,
    this.onStopAssistant,
  });

  final Workspace workspace;
  final DocumentTab tab;

  /// Stops the in-flight assistant turn from the notice banner.
  final VoidCallback? onStopAssistant;

  @override
  ConsumerState<_CanvasTopHost> createState() => _CanvasTopHostState();
}

class _CanvasTopHostState extends ConsumerState<_CanvasTopHost> {
  bool _dynamicShown = false;
  bool _prompting = false;
  StreamSubscription<CommandOutcomeNotice>? _outcomes;
  Timer? _resultTimer;
  CommandOutcomeNotice? _result;

  Workspace get workspace => widget.workspace;

  DocumentTab get tab => widget.tab;

  ToolController get _tools => widget.tab.tools;

  @override
  void initState() {
    super.initState();
    _dynamicShown = _tools.showDynamicInput;
    _prompting = _tools.isPrompting;
    _tools.addListener(_onTools);
    _outcomes = workspace.commandOutcomes.listen(_onOutcome);
  }

  @override
  void didUpdateWidget(_CanvasTopHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tab.tools != widget.tab.tools) {
      oldWidget.tab.tools.removeListener(_onTools);
      _dynamicShown = _tools.showDynamicInput;
      _prompting = _tools.isPrompting;
      _tools.addListener(_onTools);
    }
    if (oldWidget.workspace != widget.workspace) {
      _outcomes?.cancel();
      _outcomes = widget.workspace.commandOutcomes.listen(_onOutcome);
    }
  }

  @override
  void dispose() {
    _tools.removeListener(_onTools);
    _outcomes?.cancel();
    _resultTimer?.cancel();
    super.dispose();
  }

  void _onTools() {
    if (!mounted) return;
    final show = _tools.showDynamicInput;
    final prompting = _tools.isPrompting;
    if (show == _dynamicShown && prompting == _prompting) return;
    setState(() {
      _dynamicShown = show;
      _prompting = prompting;
    });
  }

  void _onOutcome(CommandOutcomeNotice notice) {
    final activeId = ref.read(workspaceNotifierProvider).activeSessionId;
    if (!mounted || notice.sessionId != activeId) return;
    _resultTimer?.cancel();
    setState(() => _result = notice);
    _resultTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _result = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final tab = widget.tab;
    // Hidden objects and locked layers follow edits and the selection, so a
    // notice can appear without a prompt or command event.
    ref.watch(
      documentTabNotifierProvider(
        tab.session.id,
      ).select((s) => (s.contentEpoch, s.selectionEpoch)),
    );
    final assistantBusy = ref.watch(
      workspaceNotifierProvider.select((s) => s.assistantBusy),
    );
    final commandLineStatus = ref.watch(
      commandLineNotifierProvider.select((s) => s.status),
    );
    final activeId = ref.watch(
      workspaceNotifierProvider.select((s) => s.activeSessionId),
    );
    // Form prompts have no command state; the pending request rebuilds this HUD
    // when one opens or closes.
    final pendingPrompt = ref.watch(pendingPromptProvider);
    final commandState = activeId == null
        ? const CommandState.idle()
        : ref.watch(commandViewProvider(activeId));
    final running = commandState is CommandRunning
        ? commandState.commandId
        : null;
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
    final controls = activeId == null
        ? null
        : workspace.promptControlsFor(activeId);
    final controlsPrompt = controls?.prompt;
    final controllerPrompt = commandState is CommandRunning
        ? commandState.prompt
        : null;
    final selection = commandState is CommandRunning
        ? commandState.selection
        : null;
    final promptMessage =
        controllerPrompt?.message ??
        controlsPrompt?.message ??
        pendingPrompt?.message;
    final promptKind =
        controllerPrompt?.kind ?? controlsPrompt?.kind ?? pendingPrompt?.kind;
    final promptKeywords =
        controllerPrompt?.keywords ??
        controlsPrompt?.keywords ??
        pendingPrompt?.keywords ??
        const <String>[];
    if (activeId != null) {
      // The object count in a selection step follows the live selection.
      ref.watch(
        documentTabNotifierProvider(activeId).select((s) => s.selectionEpoch),
      );
    }

    // Typing a point puts the cursor HUD where the guide would be. A warning
    // is not a step, so it still has a claim on the top slot.
    if (!_dynamicShown) {
      if (pickingBbox && running == null && promptMessage == null) {
        return _bboxPrompt(context);
      }
      if (running != null || promptMessage != null) {
        final basePrompt = promptMessage ?? commandLineStatus;
        if (basePrompt.isNotEmpty) {
          final title = running == null
              ? null
              : workspace.commands.find(running)?.title;
          return CommandGuideHud(
            title: title,
            action: basePrompt,
            guidance: selection != null
                ? context.l10n.selection_guide
                : promptKind == null
                ? null
                : commandLineHint(context.l10n, promptKind),
            options: promptKeywords,
            onOption: (keyword) {
              final remaining = workspace.commandLine.submit(keyword);
              if (remaining != null) {
                workspace.submitCommandLine(remaining);
              }
            },
          );
        }
      }
    }

    // A mode banner explains what the canvas currently is, so it outranks a
    // result left over from the command that opened it.
    final editedName = tab.document.editedBlockName;
    final mode = _canvasMode(
      context,
      workspace: workspace,
      onStopAssistant: widget.onStopAssistant,
      assistantBusy: assistantBusy,
      editedBlock: editedName,
      editingXref:
          editedName != null &&
          (tab.document.blocks[editedName]?.isXref ?? false),
    );
    if (mode != null) return mode;

    // The command just finished. Its result is the newest thing the user did,
    // so it outranks the persistent warning and the export status.
    if (running == null && promptMessage == null) {
      final result = _result;
      if (result != null) return _outcome(context, result);
    }

    var hiddenCount = 0;
    for (final entity in tab.document.activeEntities) {
      if (!entity.props.visible) hiddenCount += 1;
    }
    var hiddenLayers = 0;
    for (final layer in tab.document.layers.values) {
      if (!layer.visible) hiddenLayers += 1;
    }
    final lockedLayers = <String>{};
    for (final id in tab.selection.ids) {
      final entity = tab.document.entity(id);
      if (entity == null) continue;
      final layer = tab.document.layer(entity.props.layer);
      if (layer != null && layer.locked) lockedLayers.add(layer.name);
    }
    final sortedLockedLayers = lockedLayers.toList()..sort();
    final warning = _canvasWarning(
      context,
      workspace: workspace,
      hiddenCount: hiddenCount,
      hiddenLayers: hiddenLayers,
      lockedLayers: sortedLockedLayers,
    );
    if (warning != null) return warning;
    if (running == null && promptMessage == null && export != null) {
      return _exportStatus(context, workspace, export);
    }
    return const SizedBox.shrink();
  }

  Widget _bboxPrompt(BuildContext context) {
    final tokens = context.tokens;
    return CanvasTopCard(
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
}

/// A mode that explains the canvas itself: the assistant holds it read-only,
/// or a block is open for editing. These outrank a command result, because the
/// banner is what the next click will mean.
Widget? _canvasMode(
  BuildContext context, {
  required Workspace workspace,
  required VoidCallback? onStopAssistant,
  required bool assistantBusy,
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
  return null;
}

/// Ambient warnings about the view and the selection. The locked selection is
/// action-relevant, so it outranks hidden objects and off layers. A fresh
/// command result outranks the whole group so its message is not swallowed.
Widget? _canvasWarning(
  BuildContext context, {
  required Workspace workspace,
  required int hiddenCount,
  required int hiddenLayers,
  required List<String> lockedLayers,
}) {
  final l10n = context.l10n;
  if (lockedLayers.isNotEmpty) {
    final message = switch (lockedLayers.length) {
      1 => l10n.object_layer_locked(lockedLayers.single),
      2 => l10n.object_layers_locked_pair(lockedLayers[0], lockedLayers[1]),
      _ => l10n.object_layers_locked_more(
        lockedLayers.length,
        lockedLayers.first,
      ),
    };
    return _CanvasNoticeBanner(
      cardKey: const Key('canvas-selection-layer-locked'),
      icon: Icons.lock_outline,
      message: message,
      action: l10n.unlock,
      onAction: () async {
        for (final name in lockedLayers) {
          await workspace.run(
            'layer.toggleLock',
            args: {'name': name, 'locked': false},
          );
        }
      },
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
    return CanvasTopCard(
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

/// The short success or failure line after a command finishes.
///
/// The same message is already in history; this copy returns to the idle
/// guide after a few seconds so the top of the canvas does not stay busy.
Widget _outcome(BuildContext context, CommandOutcomeNotice result) {
  final tokens = context.tokens;
  final colour = result.isError ? tokens.danger : tokens.accent;
  return CanvasTopCard(
    cardKey: const Key('canvas-command-result'),
    borderColor: result.isError ? tokens.danger : tokens.accent,
    child: Row(
      children: [
        Icon(
          result.isError ? Icons.error_outline : Icons.check_circle_outline,
          size: FanCadTokens.iconMedium,
          color: colour,
        ),
        const SizedBox(width: FanCadTokens.space2),
        Expanded(
          child: Text(
            result.message,
            style: tokens.bodyStyle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    ),
  );
}

Widget _exportStatus(
  BuildContext context,
  Workspace workspace,
  ExportStateModel export,
) {
  final tokens = context.tokens;
  final l10n = context.l10n;
  final scope = switch (export.scope) {
    ExportScope.extents => l10n.export_scope_extents,
    ExportScope.view => l10n.export_scope_view,
    ExportScope.window => l10n.export_scope_window,
    ExportScope.selection => l10n.export_scope_selection,
  };
  return CanvasTopCard(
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

/// Prompt label for the cursor HUD. The distance fields follow the viewport
/// controller; this only rebuilds when the prompt text changes.
class _DynamicInputPrompt extends ConsumerWidget {
  const _DynamicInputPrompt({
    required this.workspace,
    required this.tools,
    required this.hudKey,
    required this.viewport,
    required this.distanceFocus,
    required this.angleFocus,
  });

  final Workspace workspace;
  final ToolController tools;
  final GlobalKey<DynamicInputHudState> hudKey;
  final ViewportController viewport;
  final FocusNode distanceFocus;
  final FocusNode angleFocus;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(
      commandLineNotifierProvider.select((s) => s.status),
    );
    final activeId = ref.watch(
      workspaceNotifierProvider.select((s) => s.activeSessionId),
    );
    final pendingPrompt = ref.watch(pendingPromptProvider);
    final controls = activeId == null
        ? null
        : workspace.promptControlsFor(activeId);
    final message = controls?.prompt?.message ?? pendingPrompt?.message ?? '';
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
    final activeId = ref.watch(
      workspaceNotifierProvider.select((s) => s.activeSessionId),
    );
    final awaiting =
        activeId != null && ref.watch(promptAwaitingProvider(activeId));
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
