import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../services/workspace.dart';

/// Routes the keys that are about the command, not the text in a field.
///
/// The command hub handles typing, history and candidates while its field has
/// focus. This router covers the canvas, where there is no field: Enter accepts
/// a waiting step, Backspace drops the last point of a continuous step, and
/// Space is never an accept key.
class CommandKeyRouter {
  const CommandKeyRouter(this.workspace);

  final Workspace workspace;

  KeyEventResult handleCanvasKey(KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.enter:
      case LogicalKeyboardKey.numpadEnter:
        return workspace.acceptActiveInput()
            ? KeyEventResult.handled
            : KeyEventResult.ignored;
      case LogicalKeyboardKey.backspace:
        // LINE, PLINE, SPLINE and LEADER offer Undo; dropping a point is the
        // canvas way to undo it. Steps without Undo leave the key alone.
        return workspace.undoActivePoint()
            ? KeyEventResult.handled
            : KeyEventResult.ignored;
      case LogicalKeyboardKey.space:
        // Space is a character, never Enter. With the canvas focused there is
        // nothing to type into, so it does nothing at all.
        return KeyEventResult.ignored;
      default:
        return KeyEventResult.ignored;
    }
  }
}
