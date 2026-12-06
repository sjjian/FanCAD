import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

/// Text style for a v2 run: the argument, else the document's current style.
String textStyleNameOfRun(CommandParams run, DocumentSession session) {
  final name = run.value<String>('style')?.trim() ?? '';
  return name.isEmpty ? session.document.currentTextStyle : name;
}

/// Dimension style for a v2 run: the argument, else the current DIMSTYLE.
String dimStyleNameOfRun(CommandParams run, DocumentSession session) {
  final name = run.value<String>('style')?.trim() ?? '';
  return name.isEmpty ? session.document.currentDimStyle : name;
}

List<String> vertexKeywords(int count) => [
  if (count >= 1) 'Undo',
  if (count >= 3) 'Close',
];

/// Adds [entities] in one transaction and reports what happened.
///
/// Returning the transaction on the result is what lets an AI turn be
/// summarised and undone as a unit, and what lets the UI select what was just
/// drawn without guessing at ids.
CommandResult commitDraw(
  DocumentSession session,
  CommandParams run,
  String label,
  List<CadEntity> entities, {
  String? message,
}) {
  if (entities.isEmpty) return const CommandResult.cancelled();
  final committed = editCommand(session, run, label, (transaction) {
    transaction.addAll(entities);
  });
  if (committed == null) {
    return const CommandResult.failed('Nothing was created.');
  }
  session.selection.replace(committed.change.added);
  return CommandResult(
    status: CommandStatus.ok,
    message:
        message ??
        '$label: ${committed.change.added.length} object(s) created.',
    data: {'ids': committed.change.added},
    transaction: committed,
  );
}

List<Vec2> pointList(Object? value) => parsePointsValue(value);

List<OverlayShape> dimLinearOverlay(Vec2 first, Vec2 second, Vec2 cursor) {
  final mid = first.lerp(second, 0.5);
  final horizontal = (cursor - mid).y.abs() >= (cursor - mid).x.abs();
  final a = horizontal ? Vec2(first.x, cursor.y) : Vec2(cursor.x, first.y);
  final b = horizontal ? Vec2(second.x, cursor.y) : Vec2(cursor.x, second.y);
  return [OverlayLine(first, a), OverlayLine(second, b), OverlayLine(a, b)];
}

List<OverlayShape> dimAlignedOverlay(Vec2 first, Vec2 second, Vec2 cursor) {
  final length = first.distanceTo(second);
  if (length < 1e-9) return const [];
  final unit = (second - first) / length;
  final normal = unit.perpendicular;
  var offset = (cursor - first).dot(normal);
  if (offset.abs() < 1e-6) offset = length * 0.15;
  final a = first + normal * offset;
  final b = second + normal * offset;
  return [OverlayLine(first, a), OverlayLine(second, b), OverlayLine(a, b)];
}
