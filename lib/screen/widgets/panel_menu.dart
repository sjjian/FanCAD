import 'package:fancad_widget/fancad_widget.dart';
import 'package:flutter/material.dart';

import 'panel.dart';

/// One item in a row's action menu.
class PanelMenuAction<T> {
  const PanelMenuAction({
    required this.value,
    required this.label,
    this.key,
    this.icon,
    this.enabled = true,
    this.danger = false,
    this.disabledReason,
  });

  final T value;
  final String label;
  final Key? key;
  final IconData? icon;
  final bool enabled;
  final bool danger;

  /// Shown after the label when the action is disabled, so the menu says why
  /// instead of leaving the user with a greyed-out verb.
  final String? disabledReason;
}

/// A row's trailing "more" button.
///
/// The menu opens to the right of the button, over the canvas, using the same
/// shell as the properties value flyout. Row secondary-click must not open it.
class PanelMoreButton<T> extends StatefulWidget {
  const PanelMoreButton({
    super.key,
    required this.actions,
    required this.onSelected,
    this.tooltip,
  });

  final List<PanelMenuAction<T>> actions;
  final ValueChanged<T> onSelected;
  final String? tooltip;

  @override
  State<PanelMoreButton<T>> createState() => _PanelMoreButtonState<T>();
}

class _PanelMoreButtonState<T> extends State<PanelMoreButton<T>> {
  static const double _maxMenuHeight = 360;

  final FocusNode _focus = FocusNode(debugLabel: 'panel-more');

  /// A mouse click should not leave a keyboard focus ring on the button after
  /// the menu closes. Keyboard activation still restores focus.
  bool _openedByPointer = false;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    if (widget.actions.isEmpty) {
      _openedByPointer = false;
      return;
    }
    final openedByPointer = _openedByPointer;
    _openedByPointer = false;
    final items = <PopupMenuEntry<T>>[];
    var separated = false;
    for (final action in widget.actions) {
      if (action.danger && !separated && items.isNotEmpty) {
        items.add(const PopupMenuDivider());
        separated = true;
      }
      items.add(
        fanCadMenuItem<T>(
          context,
          key: action.key,
          value: action.value,
          label: _label(action),
          icon: action.icon,
          enabled: action.enabled,
          danger: action.danger,
          reserveLeading: true,
          height: 28,
        ),
      );
    }
    final chosen = await _showFlyout<T>(
      context,
      width: 220,
      maxHeight: _maxMenuHeight,
      items: items,
    );
    if (!mounted) return;
    if (!openedByPointer) _focus.requestFocus();
    if (chosen == null) return;
    widget.onSelected(chosen);
  }

  String _label(PanelMenuAction<T> action) {
    final reason = action.disabledReason;
    if (action.enabled || reason == null || reason.isEmpty) return action.label;
    return '${action.label} ($reason)';
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _openedByPointer = true,
      child: FanCadIconButton(
        focusNode: _focus,
        icon: Icons.more_horiz,
        tooltip: widget.tooltip,
        size: PanelHeader.actionSize,
        visualSize: PanelHeader.rowActionSize,
        iconSize: FanCadTokens.iconSmall,
        onPressed: _open,
      ),
    );
  }
}

/// Opens a menu just right of [anchorContext].
Future<T?> _showFlyout<T>(
  BuildContext anchorContext, {
  required double width,
  required List<PopupMenuEntry<T>> items,
  double? maxHeight,
}) {
  final box = anchorContext.findRenderObject();
  final overlay = Overlay.maybeOf(anchorContext)?.context.findRenderObject();
  if (box is! RenderBox || !box.hasSize || overlay is! RenderBox) {
    return Future<T?>.value();
  }
  final origin = box.localToGlobal(Offset.zero, ancestor: overlay);
  final anchorX = origin.dx + box.size.width + FanCadTokens.space1;
  final anchorY = origin.dy;
  return showFanCadMenu<T>(
    context: anchorContext,
    position: RelativeRect.fromLTRB(anchorX, anchorY, anchorX, anchorY),
    placement: FanCadMenuPlacement.cursor,
    width: width,
    maxHeight: maxHeight,
    color: anchorContext.tokens.surface,
    items: items,
  );
}
