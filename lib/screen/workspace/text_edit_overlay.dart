import 'dart:math' as math;

import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';
import 'package:fancad_widget/fancad_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../commands/edit/helpers.dart';
import '../../l10n/l10n.dart';

const _chipHeight = 22.0;
const _styleChipWidth = 108.0;
const _numberFieldWidth = 44.0;

/// A floating card parked at the double-click.
class TextEditOverlay extends StatefulWidget {
  const TextEditOverlay({
    super.key,
    required this.entity,
    required this.viewport,
    this.styleNames = const [],
    this.document,
    this.anchor,
    required this.onCommit,
    this.onPreview,
    required this.onCancel,
  });

  final CadEntity entity;
  final CadViewport viewport;

  /// Drawing text styles, used by the style menu.
  final List<String> styleNames;

  /// Needed so a dimension field can read the `*D` note instead of the
  /// stored measurement.
  final CadDocument? document;

  /// World point under the double-click. The card's top-left sits here so
  /// it lines up with the cursor instead of the CAD insertion.
  final Vec2? anchor;
  final ValueChanged<TextEditCommit> onCommit;

  /// Live editor state, so the CAD entity can follow before save.
  final ValueChanged<TextEditCommit>? onPreview;
  final VoidCallback onCancel;

  @override
  State<TextEditOverlay> createState() => _TextEditOverlayState();
}

/// The text toolbar and content area, without the floating window.
///
/// Shared by the text overlay and the ATTDEF editor: the ATTDEF editor keeps
/// the same content and formatting surface and adds its definition fields
/// beside it.
class TextEditSurface extends StatefulWidget {
  const TextEditSurface({
    super.key,
    required this.entity,
    this.document,
    this.styleNames = const [],
    this.autofocus = true,
    this.showSaveAction = true,
    required this.onCommit,
    this.onPreview,
    this.onCancel,
  });

  final CadEntity entity;
  final CadDocument? document;
  final List<String> styleNames;

  final bool autofocus;
  final bool showSaveAction;
  final ValueChanged<TextEditCommit> onCommit;
  final ValueChanged<TextEditCommit>? onPreview;
  final VoidCallback? onCancel;

  @override
  State<TextEditSurface> createState() => TextEditSurfaceState();
}

class _TextEditOverlayState extends State<TextEditOverlay> {
  final GlobalKey<TextEditSurfaceState> _surfaceKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final placement = textEditPlacementOf(widget.entity);
    if (placement == null) return const SizedBox.shrink();
    final l10n = context.l10n;
    final viewport = widget.viewport;
    final origin = viewport.toScreen(widget.anchor ?? placement.origin);
    final hasFormatRow =
        textJustifyKeyOf(widget.entity) != null ||
        textColumnWidthOf(widget.entity) != null ||
        textWidthFactorOf(widget.entity) != null ||
        textObliqueOf(widget.entity) != null;
    final toolbarHeight =
        FanCadTokens.filterBarHeight +
        (hasFormatRow ? FanCadTokens.filterBarHeight : 0) +
        FanCadTokens.space1 * 2;
    final noteHeight = placement.multiline ? 120.0 : 88.0;

    return FanCadCanvasWindow(
      title: l10n.edit_object_window(widget.entity.displayId),
      origin: origin,
      bounds: viewport.size,
      initialSize: Size(
        520,
        FanCadTokens.tabBarHeight + toolbarHeight + noteHeight + 1,
      ),
      minSize: const Size(380, 200),
      closeTooltip: l10n.close,
      onClose: widget.onCancel,
      onBarrierTap: () => _surfaceKey.currentState?.commit(),
      child: TextEditSurface(
        key: _surfaceKey,
        entity: widget.entity,
        document: widget.document,
        styleNames: widget.styleNames,
        onCommit: widget.onCommit,
        onPreview: widget.onPreview,
        onCancel: widget.onCancel,
      ),
    );
  }
}

class TextEditSurfaceState extends State<TextEditSurface> {
  late final TextEditingController _controller;
  late final TextEditingController _height;
  late final TextEditingController _rotation;
  late final TextEditingController _columnWidth;
  late final TextEditingController _widthFactor;
  late final TextEditingController _oblique;
  late final FocusNode _focus;
  late final bool _multiline;
  late final bool _canHeight;
  late final bool _canRotation;
  late final bool _canStyle;
  late final bool _canColumnWidth;
  late final bool _canWidthFactor;
  late final bool _canOblique;
  late final bool _canJustify;
  late final String? _initialJustify;
  late final String? _initialStyle;
  late CadColor _color;
  String? _justify;
  String? _style;
  late String _checkpoint;
  final List<String> _undoStack = [];
  final List<String> _redoStack = [];
  var _applyingHistory = false;

  @override
  void initState() {
    super.initState();
    final entity = widget.entity;
    _multiline = textEditPlacementOf(entity)?.multiline ?? false;
    _canHeight = textHeightOf(entity) != null;
    _canRotation = textRotationOf(entity, document: widget.document) != null;
    _canStyle = textStyleNameOf(entity) != null;
    _canColumnWidth = textColumnWidthOf(entity) != null;
    _canWidthFactor = textWidthFactorOf(entity) != null;
    _canOblique = textObliqueOf(entity) != null;
    _canJustify = textJustifyKeyOf(entity) != null;
    _initialJustify = textJustifyKeyOf(entity);
    _initialStyle = textStyleNameOf(entity);
    _justify = _initialJustify;
    _style = _initialStyle;
    _color = entity.props.color;
    _controller = TextEditingController(
      text: textEditFieldValue(entity, document: widget.document),
    );
    _controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _controller.text.length,
    );
    _height = TextEditingController(text: _numberOrEmpty(textHeightOf(entity)));
    _rotation = TextEditingController(
      text: _numberOrEmpty(
        _degreesOf(textRotationOf(entity, document: widget.document)),
      ),
    );
    _columnWidth = TextEditingController(
      text: _numberOrEmpty(textColumnWidthOf(entity)),
    );
    _widthFactor = TextEditingController(
      text: _numberOrEmpty(textWidthFactorOf(entity)),
    );
    _oblique = TextEditingController(
      text: _numberOrEmpty(_degreesOf(textObliqueOf(entity))),
    );
    _checkpoint = _controller.text;
    _controller.addListener(_onContentsChanged);
    _height.addListener(_emitPreview);
    _rotation.addListener(_emitPreview);
    _columnWidth.addListener(_emitPreview);
    _widthFactor.addListener(_emitPreview);
    _oblique.addListener(_emitPreview);
    _focus = FocusNode(
      onKeyEvent: (node, event) {
        if (event is! KeyDownEvent) return KeyEventResult.ignored;
        if (event.logicalKey == LogicalKeyboardKey.escape) {
          widget.onCancel?.call();
          return KeyEventResult.handled;
        }
        if (!_multiline && event.logicalKey == LogicalKeyboardKey.enter) {
          commit();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.autofocus) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _controller.removeListener(_onContentsChanged);
    _height.removeListener(_emitPreview);
    _rotation.removeListener(_emitPreview);
    _columnWidth.removeListener(_emitPreview);
    _widthFactor.removeListener(_emitPreview);
    _oblique.removeListener(_emitPreview);
    _controller.dispose();
    _height.dispose();
    _rotation.dispose();
    _columnWidth.dispose();
    _widthFactor.dispose();
    _oblique.dispose();
    _focus.dispose();
    super.dispose();
  }

  List<String> get _styles {
    final names = <String>[];
    for (final name in widget.styleNames) {
      if (name.isNotEmpty && !names.contains(name)) names.add(name);
    }
    final current = _style;
    if (current != null && current.isNotEmpty && !names.contains(current)) {
      names.insert(0, current);
    }
    return names;
  }

  bool get _hasFormatRow =>
      _canJustify || _canColumnWidth || _canWidthFactor || _canOblique;

  String get _hAlign =>
      _justify != null && _justify!.length > 1 ? _justify![1] : 'l';

  String get _vAlign =>
      _justify != null && _justify!.isNotEmpty ? _justify![0] : 'b';

  void _onContentsChanged() {
    if (_applyingHistory) return;
    final text = _controller.text;
    if (text == _checkpoint) return;
    _undoStack.add(_checkpoint);
    _checkpoint = text;
    _redoStack.clear();
    setState(() {});
    _emitPreview();
  }

  void _restoreContents(String text) {
    _applyingHistory = true;
    _checkpoint = text;
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _applyingHistory = false;
    setState(() {});
    _emitPreview();
  }

  void _undoContents() {
    if (_undoStack.isEmpty) return;
    _redoStack.add(_controller.text);
    _restoreContents(_undoStack.removeLast());
  }

  void _redoContents() {
    if (_redoStack.isEmpty) return;
    _undoStack.add(_controller.text);
    _restoreContents(_redoStack.removeLast());
  }

  void _setHAlign(String col) {
    final row = _justify != null && _justify!.isNotEmpty
        ? _justify![0]
        : (_multiline ? 't' : 'b');
    setState(() => _justify = '$row$col');
    _emitPreview();
  }

  void _setVAlign(String row) {
    final col = _justify != null && _justify!.length > 1 ? _justify![1] : 'l';
    setState(() => _justify = '$row$col');
    _emitPreview();
  }

  void _setStyle(String name) {
    setState(() => _style = name);
    _emitPreview();
  }

  void _setColor(CadColor color) {
    setState(() => _color = color);
    _emitPreview();
  }

  TextEditCommit _liveCommit() => TextEditCommit(
    field: _controller.text,
    height: _liveNumber(_height, _canHeight),
    color: _color,
    justify: _justify,
    width: _liveNumber(_columnWidth, _canColumnWidth),
    rotation: _liveNumber(_rotation, _canRotation),
    style: _style,
    widthFactor: _liveNumber(_widthFactor, _canWidthFactor),
    oblique: _liveNumber(_oblique, _canOblique),
  );

  double? _liveNumber(TextEditingController controller, bool allowed) {
    if (!allowed) return null;
    return double.tryParse(controller.text.trim());
  }

  void _emitPreview() {
    widget.onPreview?.call(_liveCommit());
  }

  /// The current content and formatting, with unchanged fields left null.
  TextEditCommit get value => _commitValue();

  void commit() => widget.onCommit(_commitValue());

  TextEditCommit _commitValue() => TextEditCommit(
    field: _controller.text,
    height: _changedNumber(_height, textHeightOf(widget.entity)),
    color: _color != widget.entity.props.color ? _color : null,
    justify: _justify != null && _justify != _initialJustify ? _justify : null,
    width: _changedNumber(_columnWidth, textColumnWidthOf(widget.entity)),
    rotation: _changedNumber(
      _rotation,
      _degreesOf(textRotationOf(widget.entity, document: widget.document)),
    ),
    style: _canStyle && _style != null && _style != _initialStyle
        ? _style
        : null,
    widthFactor: _changedNumber(_widthFactor, textWidthFactorOf(widget.entity)),
    oblique: _changedNumber(_oblique, _degreesOf(textObliqueOf(widget.entity))),
  );

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final l10n = context.l10n;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): commit,
        const SingleActivator(LogicalKeyboardKey.keyS, meta: true): commit,
      },
      child: Shortcuts(
        shortcuts: {
          const SingleActivator(LogicalKeyboardKey.escape):
              const _CancelTextIntent(),
          if (!_multiline)
            const SingleActivator(LogicalKeyboardKey.enter):
                const _CommitTextIntent(),
        },
        child: Actions(
          actions: {
            _CancelTextIntent: CallbackAction<_CancelTextIntent>(
              onInvoke: (_) {
                widget.onCancel?.call();
                return null;
              },
            ),
            _CommitTextIntent: CallbackAction<_CommitTextIntent>(
              onInvoke: (_) {
                commit();
                return null;
              },
            ),
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ColoredBox(
                color: tokens.surfaceRaised,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: FanCadTokens.space1,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _toolbarLine(
                        leading: [
                          _historyCluster(l10n),
                          if (_canStyle) _styleChip(tokens, l10n),
                          _colorChip(l10n),
                          if (_canHeight)
                            _iconField(
                              key: const Key('text-edit-height'),
                              icon: Icons.format_size,
                              tooltip: l10n.height,
                              controller: _height,
                              tokens: tokens,
                            ),
                          if (_canRotation)
                            _iconField(
                              key: const Key('text-edit-rotation'),
                              icon: Icons.rotate_right,
                              tooltip: l10n.rotation,
                              controller: _rotation,
                              tokens: tokens,
                            ),
                        ],
                      ),
                      if (_hasFormatRow)
                        _toolbarLine(
                          leading: [
                            if (_canJustify) _justifyGroup(tokens, l10n),
                            if (_canColumnWidth)
                              _iconField(
                                key: const Key('text-edit-width'),
                                icon: Icons.wrap_text,
                                tooltip: l10n.column_width,
                                controller: _columnWidth,
                                tokens: tokens,
                              ),
                            if (_canOblique)
                              _iconField(
                                key: const Key('text-edit-oblique'),
                                icon: Icons.format_italic,
                                tooltip: l10n.oblique,
                                controller: _oblique,
                                tokens: tokens,
                              ),
                            if (_canWidthFactor)
                              _iconField(
                                key: const Key('text-edit-width-factor'),
                                icon: Icons.text_fields,
                                tooltip: l10n.width_factor,
                                controller: _widthFactor,
                                tokens: tokens,
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
              const FanCadHairline(strong: false),
              Expanded(
                child: TextField(
                  key: const Key('text-edit-field'),
                  controller: _controller,
                  focusNode: _focus,
                  autofocus: widget.autofocus,
                  expands: true,
                  maxLines: null,
                  minLines: null,
                  textAlign: TextAlign.left,
                  textAlignVertical: TextAlignVertical.top,
                  style: tokens.bodyStyle,
                  cursorColor: tokens.accent,
                  cursorWidth: 1.5,
                  decoration: const InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.fromLTRB(
                      FanCadTokens.space1,
                      FanCadTokens.space2,
                      FanCadTokens.space1,
                      FanCadTokens.space2,
                    ),
                  ),
                  onSubmitted: (_) => commit(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _historyCluster(AppLocalizations l10n) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.showSaveAction) ...[
          FanCadIconButton(
            key: const Key('text-edit-save'),
            icon: Icons.save_outlined,
            tooltip: l10n.save,
            size: 24,
            onPressed: commit,
          ),
          _itemGap(),
        ],
        FanCadIconButton(
          key: const Key('text-edit-undo'),
          icon: Icons.undo,
          tooltip: l10n.undo,
          size: 24,
          enabled: _undoStack.isNotEmpty,
          onPressed: _undoContents,
        ),
        _itemGap(),
        FanCadIconButton(
          key: const Key('text-edit-redo'),
          icon: Icons.redo,
          tooltip: l10n.redo,
          size: 24,
          enabled: _redoStack.isNotEmpty,
          onPressed: _redoContents,
        ),
      ],
    );
  }

  Widget _toolbarLine({required List<Widget> leading}) {
    return SizedBox(
      height: FanCadTokens.filterBarHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: FanCadTokens.space1),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var i = 0; i < leading.length; i++) ...[
                if (i > 0) _itemGap(),
                leading[i],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _itemGap() => const SizedBox(width: FanCadTokens.space1);

  Widget _chip({required Widget child, double? width}) {
    final tokens = context.tokens;
    return Container(
      width: width,
      height: _chipHeight,
      padding: const EdgeInsets.symmetric(horizontal: FanCadTokens.space1),
      decoration: BoxDecoration(
        color: tokens.surface,
        border: Border.all(color: tokens.border),
        borderRadius: BorderRadius.circular(FanCadTokens.radiusSmall),
      ),
      child: child,
    );
  }

  Widget _styleChip(FanCadTokens tokens, AppLocalizations l10n) {
    final styles = _styles;
    final label = Text(
      _style ?? '',
      style: tokens.monoStyle,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
    if (styles.isEmpty) {
      return _chip(
        width: _styleChipWidth,
        child: Align(
          alignment: Alignment.centerLeft,
          child: KeyedSubtree(key: const Key('text-edit-style'), child: label),
        ),
      );
    }
    return FanCadMenuButton<String>(
      key: const Key('text-edit-style'),
      placement: FanCadMenuPlacement.down,
      tooltip: l10n.style,
      onSelected: (name) => _setStyle(name),
      itemBuilder: (context) => [
        for (final name in styles)
          fanCadMenuItem(
            context,
            value: name,
            label: name,
            checked: name == _style,
          ),
      ],
      child: _chip(
        width: _styleChipWidth,
        child: Row(
          children: [
            Expanded(child: label),
            Icon(
              Icons.expand_more,
              size: FanCadTokens.iconSmall,
              color: tokens.textMuted,
            ),
          ],
        ),
      ),
    );
  }

  Widget _colorChip(AppLocalizations l10n) {
    return _ColorField(
      key: const Key('text-edit-color'),
      color: _color,
      label: _colorCaption(l10n),
      byLayerLabel: l10n.by_layer,
      byBlockLabel: l10n.by_block,
      tooltip: l10n.colour,
      onChanged: _setColor,
    );
  }

  String _colorCaption(AppLocalizations l10n) => switch (_color.kind) {
    ColorKind.byLayer => l10n.by_layer,
    ColorKind.byBlock => l10n.by_block,
    ColorKind.indexed => '${_color.value}',
    ColorKind.trueColor => '#${_color.value.toRadixString(16).padLeft(6, '0')}',
  };

  Widget _iconField({
    required Key key,
    required IconData icon,
    required String tooltip,
    required TextEditingController controller,
    required FanCadTokens tokens,
  }) {
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 500),
      child: _chip(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: FanCadTokens.iconSmall, color: tokens.textMuted),
            const SizedBox(width: FanCadTokens.space1),
            SizedBox(
              width: _numberFieldWidth,
              child: TextField(
                key: key,
                controller: controller,
                style: tokens.monoStyle,
                cursorColor: tokens.accent,
                cursorWidth: 1.5,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                ),
                onSubmitted: (_) => commit(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _justifyGroup(FanCadTokens tokens, AppLocalizations l10n) {
    final buttons = [
      _alignButton(
        Icons.format_align_left,
        l10n.justify,
        _hAlign == 'l',
        () => _setHAlign('l'),
      ),
      _alignButton(
        Icons.format_align_center,
        l10n.justify,
        _hAlign == 'c',
        () => _setHAlign('c'),
      ),
      _alignButton(
        Icons.format_align_right,
        l10n.justify,
        _hAlign == 'r',
        () => _setHAlign('r'),
      ),
      _alignButton(
        Icons.vertical_align_top,
        l10n.justify,
        _vAlign == 't',
        () => _setVAlign('t'),
      ),
      _alignButton(
        Icons.vertical_align_center,
        l10n.justify,
        _vAlign == 'm',
        () => _setVAlign('m'),
      ),
      _alignButton(
        Icons.vertical_align_bottom,
        l10n.justify,
        _vAlign == 'b',
        () => _setVAlign('b'),
      ),
    ];
    return Row(
      key: const Key('text-edit-justify'),
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < buttons.length; i++) ...[
          if (i > 0) _itemGap(),
          buttons[i],
        ],
      ],
    );
  }

  Widget _alignButton(
    IconData icon,
    String tooltip,
    bool active,
    VoidCallback onPressed,
  ) {
    return FanCadIconButton(
      icon: icon,
      tooltip: tooltip,
      isActive: active,
      showActiveBar: true,
      size: 24,
      iconSize: FanCadTokens.iconSmall,
      onPressed: onPressed,
    );
  }
}

class _CancelTextIntent extends Intent {
  const _CancelTextIntent();
}

class _CommitTextIntent extends Intent {
  const _CommitTextIntent();
}

double? _degreesOf(double? radians) =>
    radians == null ? null : radians * 180 / math.pi;

String _numberOrEmpty(double? value) => value == null ? '' : _numberText(value);

String _numberText(double value) {
  final text = value.toStringAsFixed(4);
  return text.contains('.') ? text.replaceFirst(RegExp(r'\.?0+$'), '') : text;
}

double? _changedNumber(TextEditingController controller, double? current) {
  if (current == null) return null;
  final parsed = double.tryParse(controller.text.trim());
  if (parsed == null) return null;
  if ((parsed - current).abs() < 1e-9) return null;
  return parsed;
}

/// ACI swatch menu: ByLayer and the seven standard colours.
class _ColorField extends StatelessWidget {
  const _ColorField({
    super.key,
    required this.color,
    required this.label,
    required this.byLayerLabel,
    required this.byBlockLabel,
    required this.tooltip,
    required this.onChanged,
  });

  static const _swatches = [1, 2, 3, 4, 5, 6, 7, 8, 9];

  final CadColor color;
  final String label;
  final String byLayerLabel;
  final String byBlockLabel;
  final String tooltip;
  final ValueChanged<CadColor> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final palette = tokens.isDark ? AciPalette.dark : AciPalette.light;
    final swatch = color.isInherited
        ? tokens.textFaint
        : palette.colorOf(color);
    return FanCadMenuButton<CadColor>(
      placement: FanCadMenuPlacement.down,
      tooltip: tooltip,
      onSelected: onChanged,
      itemBuilder: (context) => [
        fanCadMenuItem(
          context,
          value: const CadColor.byLayer(),
          label: byLayerLabel,
          checked: color.kind == ColorKind.byLayer,
        ),
        fanCadMenuItem(
          context,
          value: const CadColor.byBlock(),
          label: byBlockLabel,
          checked: color.kind == ColorKind.byBlock,
        ),
        for (final index in _swatches)
          fanCadMenuItem(
            context,
            value: CadColor.indexed(index),
            label: '$index',
            checked: color.kind == ColorKind.indexed && color.value == index,
            leading: _swatchBox(
              palette.colorOf(CadColor.indexed(index)),
              tokens.border,
            ),
          ),
      ],
      child: Container(
        width: 92,
        height: 22,
        padding: const EdgeInsets.symmetric(horizontal: FanCadTokens.space1),
        decoration: BoxDecoration(
          color: tokens.surface,
          border: Border.all(color: tokens.border),
          borderRadius: BorderRadius.circular(FanCadTokens.radiusSmall),
        ),
        child: Row(
          children: [
            _swatchBox(swatch, tokens.border),
            const SizedBox(width: FanCadTokens.space1),
            Expanded(
              child: Text(
                label,
                style: tokens.monoStyle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Icon(
              Icons.expand_more,
              size: FanCadTokens.iconSmall,
              color: tokens.textMuted,
            ),
          ],
        ),
      ),
    );
  }

  Widget _swatchBox(Color color, Color border) {
    return Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        color: color,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}
