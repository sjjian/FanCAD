import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/l10n.dart';
import 'canvas_window.dart';
import 'dialog_buttons.dart';
import 'tokens.dart';

/// Shows a modal, movable form window.
///
/// The builder must return a [FanCadFormWindow] (or another widget that
/// resolves to a positioned [FanCadCanvasWindow]) so it can sit directly in
/// the route's stack.
Future<T?> showFanCadFormWindow<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black.withValues(alpha: 0.4),
    pageBuilder: (context, _, _) => Stack(children: [builder(context)]),
  );
}

/// A form editor in the same floating window as the canvas text editors.
class FanCadFormWindow extends StatelessWidget {
  const FanCadFormWindow({
    super.key,
    required this.name,
    required this.title,
    required this.child,
    this.footer,
    this.initialSize = const Size(520, 620),
    this.minSize = const Size(420, 360),
    this.maxSize,
    this.onClose,
  });

  /// Prefix for the window keys and the unique name among canvas windows.
  final String name;
  final String title;
  final Widget child;
  final Widget? footer;
  final Size initialSize;
  final Size minSize;
  final Size? maxSize;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final bounds = MediaQuery.sizeOf(context);
    final origin = Offset(
      (bounds.width - initialSize.width) / 2,
      (bounds.height - initialSize.height) / 2,
    );
    void close() => (onClose ?? () => Navigator.of(context).pop())();

    return FanCadCanvasWindow(
      key: Key(name),
      name: name,
      title: title,
      origin: origin,
      bounds: bounds,
      initialSize: initialSize,
      minSize: minSize,
      maxSize: maxSize,
      closeTooltip: context.l10n.close,
      onClose: close,
      footer: footer,
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: (node, event) {
          if (event is KeyDownEvent &&
              event.logicalKey == LogicalKeyboardKey.escape) {
            close();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: child,
      ),
    );
  }
}

/// The shared footer for [FanCadFormWindow]: error on the left, actions right.
class FanCadFormFooter extends StatelessWidget {
  const FanCadFormFooter({
    super.key,
    required this.cancelKey,
    required this.actionKey,
    required this.actionLabel,
    required this.onCancel,
    required this.onAction,
    this.error,
  });

  final Key cancelKey;
  final Key actionKey;
  final String actionLabel;
  final VoidCallback onCancel;
  final VoidCallback? onAction;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: FanCadTokens.space4,
        vertical: FanCadTokens.space2,
      ),
      child: Row(
        children: [
          Expanded(
            child: error == null
                ? const SizedBox.shrink()
                : Text(
                    error!,
                    style: tokens.labelStyle.copyWith(color: tokens.danger),
                  ),
          ),
          OutlinedButton(
            key: cancelKey,
            style: fanCadSecondaryActionStyle(tokens),
            onPressed: onCancel,
            child: Text(l10n.cancel, style: tokens.bodyStyle),
          ),
          const SizedBox(width: FanCadTokens.space2),
          FilledButton(
            key: actionKey,
            style: fanCadPrimaryActionStyle(),
            onPressed: onAction,
            child: Text(actionLabel),
          ),
        ],
      ),
    );
  }
}
