import 'dart:async';

import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';
import '../../../models/command_interaction.dart';

import '../../../services/command/command_runs.dart';

/// One command's wait for objects on one drawing tab.
///
/// The ordinary selection tool keeps the pointer: clicking, Shift/Ctrl-clicking,
/// window selection and clearing all behave as they do when no command is
/// running. This step only watches [DocumentSession.selection] and decides when
/// the answer is ready, so the properties panel, status bar and canvas always
/// show the same selection the command will receive.
///
/// While the step is active the objects are read-only: grips are hidden and a
/// click on a grip selects instead of stretching.
class SelectionStep {
  SelectionStep({
    required this.session,
    required this.tools,
    this.mode = SelectionMode.multiple,
    this.minCount = 1,
    this.initial = SelectionInitial.keep,
    this.filter,
    this.autoAcceptSingleOnChange = true,
    this.onChanged,
  });

  final DocumentSession session;
  final ToolController tools;
  final SelectionMode mode;
  final int minCount;
  final SelectionInitial initial;
  final SelectionFilter? filter;

  /// Whether a single pick accepts immediately.
  ///
  /// A preselection that already contains one object still waits for Enter;
  /// only a selection change after the step starts auto-accepts.
  final bool autoAcceptSingleOnChange;

  /// Reports the live count and Enter availability to the command run.
  final void Function(CommandSelectionView)? onChanged;

  final Completer<List<int>> _result = Completer<List<int>>();
  StreamSubscription<Set<int>>? _changes;
  bool _started = false;
  bool _ended = false;

  /// Completes with the accepted ids, or an empty list when the step is torn
  /// down because the keyboard won.
  Future<List<int>> get result => _result.future;

  /// Objects in the live selection that the filter accepts.
  Iterable<int> get _matchingIds sync* {
    for (final id in session.selection.ids) {
      final entity = session.document.entity(id);
      if (entity == null) continue;
      if (filter != null && !filter!.matches(entity)) continue;
      yield id;
    }
  }

  /// How many filtered objects are selected right now.
  int get count => _matchingIds.length;

  /// Whether Enter may accept the current selection.
  bool get canAccept => count >= minCount;

  /// The value Enter would return.
  ///
  /// A single-object step narrows a larger window selection to the first pick.
  List<int> get acceptedIds {
    final ids = _matchingIds;
    if (mode == SelectionMode.single) {
      return ids.isEmpty ? const [] : [ids.first];
    }
    return List<int>.unmodifiable(ids);
  }

  /// Starts watching the selection and makes objects read-only.
  void start() {
    if (_started) return;
    _started = true;
    if (initial == SelectionInitial.clear) session.selection.clear();
    _setReadOnly(true);
    _changes = session.selection.changes.listen(_onSelectionChanged);
    _notify();
  }

  void _onSelectionChanged(Set<int> ids) {
    if (_ended) return;
    _notify();
    if (mode != SelectionMode.single || !autoAcceptSingleOnChange) return;
    if (count >= minCount) _complete(acceptedIds);
  }

  void _complete(List<int> ids) {
    if (_result.isCompleted) return;
    _result.complete(List<int>.unmodifiable(ids));
    end();
  }

  /// Ends the wait without resolving it, keeping the selection.
  ///
  /// This is the cleanup path when Enter won the race or the command was
  /// cancelled. The drawn selection is the user's work and is never cleared
  /// here.
  void end() {
    if (_ended) return;
    _ended = true;
    _changes?.cancel();
    _changes = null;
    _setReadOnly(false);
    if (!_result.isCompleted) _result.complete(const []);
    _notify();
  }

  void _notify() => onChanged?.call(
    CommandSelectionView(
      count: count,
      minCount: minCount,
      canAccept: canAccept,
    ),
  );

  void _setReadOnly(bool value) {
    final tool = tools.defaultTool;
    if (tool is! SelectionTool) return;
    tool.readOnly = value;
    if (!tools.isDisposed) tools.requestRepaint();
  }
}
