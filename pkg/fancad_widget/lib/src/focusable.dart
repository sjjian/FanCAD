import 'package:flutter/material.dart';

/// A shared focus/hover/activation shell for custom, non-Material controls.
///
/// Flutter supplies Tab traversal and maps Enter/Space to [ActivateIntent];
/// this widget supplies the focus node, the primary-focus state, hover state,
/// and the action that turns [ActivateIntent] into the control's own callback.
class FanCadFocusable extends StatefulWidget {
  const FanCadFocusable({
    super.key,
    required this.builder,
    this.onActivate,
    this.onHoverChanged,
    this.focusable = true,
    this.trackHover = true,
    this.mouseCursor,
    this.focusNode,
    this.debugLabel,
  });

  final Widget Function(BuildContext context, bool hovered, bool focused)
  builder;
  final VoidCallback? onActivate;
  final ValueChanged<bool>? onHoverChanged;
  final bool focusable;
  final bool trackHover;
  final MouseCursor? mouseCursor;

  /// An externally owned node. When omitted, this widget owns and disposes one.
  final FocusNode? focusNode;
  final String? debugLabel;

  @override
  State<FanCadFocusable> createState() => _FanCadFocusableState();
}

class _FanCadFocusableState extends State<FanCadFocusable> {
  FocusNode? _ownedFocus;
  late FocusNode _focus;
  bool _hovered = false;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focus = widget.focusNode ?? _createOwnedFocus();
    _focus.addListener(_onFocusChanged);
  }

  @override
  void didUpdateWidget(covariant FanCadFocusable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      _focus.removeListener(_onFocusChanged);
      _ownedFocus?.dispose();
      _ownedFocus = null;
      _focus = widget.focusNode ?? _createOwnedFocus();
      _focus.addListener(_onFocusChanged);
      _focused = _focus.hasPrimaryFocus;
    }
    if (!widget.trackHover) _hovered = false;
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocusChanged);
    _ownedFocus?.dispose();
    super.dispose();
  }

  FocusNode _createOwnedFocus() {
    _ownedFocus = FocusNode(debugLabel: widget.debugLabel);
    return _ownedFocus!;
  }

  void _onFocusChanged() {
    final focused = _focus.hasPrimaryFocus;
    if (focused == _focused) return;
    setState(() => _focused = focused);
  }

  void _setHovered(bool value) {
    if (_hovered == value) return;
    setState(() => _hovered = value);
    widget.onHoverChanged?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    final cursor =
        widget.mouseCursor ??
        (widget.focusable
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic);
    Widget focusable = FocusableActionDetector(
      focusNode: _focus,
      enabled: widget.focusable,
      mouseCursor: cursor,
      actions: widget.onActivate == null
          ? null
          : <Type, Action<Intent>>{
              ActivateIntent: CallbackAction<ActivateIntent>(
                onInvoke: (_) {
                  widget.onActivate?.call();
                  return null;
                },
              ),
            },
      child: widget.builder(context, widget.trackHover && _hovered, _focused),
    );
    if (widget.trackHover) {
      focusable = MouseRegion(
        cursor: cursor,
        onEnter: (_) => _setHovered(true),
        onExit: (_) => _setHovered(false),
        child: focusable,
      );
    }
    return focusable;
  }
}
