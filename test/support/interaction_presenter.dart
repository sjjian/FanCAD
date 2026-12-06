import 'package:fancad/fancad.dart';
import 'package:fancad/screen/commands/interactions.dart';
import 'package:fancad/screen/widgets/interaction/command_interaction_widget.dart';
import 'package:fancad/screen/widgets/interaction/interaction_tools.dart';
import 'package:fancad/screen/widgets/interaction/interaction_widgets.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

/// Answers command prompts without a widget tree.
///
/// Widget tests mount the real interaction widget. Headless tests need the same
/// values but no frames, so they await the shared declared-step collector and
/// hand its result back through [CommandSession].
void bindHeadlessPresenter(WorkspaceNotifier workspace) {
  workspace.commandRuns.bind(
    registry: workspace.commands,
    services: workspace.commandServices,
    write: workspace.commandLine.write,
    presenter: (session) => _present(workspace, session),
  );
}

Future<void> _present(
  WorkspaceNotifier workspace,
  CommandSession session,
) async {
  final tab = workspace.tabs
      .where((tab) => tab.session.id == session.tabId)
      .firstOrNull;
  if (tab == null) {
    session.cancel();
    return;
  }
  final run = workspace.commandRuns.runFor(session.tabId);
  final tools = InteractionTools(
    tabId: session.tabId,
    session: tab.session,
    tools: tab.tools,
    commandLine: workspace.commandLine,
    state: run.promptState,
    reportMarkers: (markers) =>
        run.reportInteraction(collectedPointCount: markers.length),
    onSelectionChanged: run.updateSelection,
    onPick: (point) => run.reportInteraction(lastPick: point),
    onSelectionStep: (step) => run.reportInteraction(selectionStep: step),
    onPointCount: (count) => run.reportInteraction(collectedPointCount: count),
  );
  try {
    session.submit(
      session.commandId == 'draw.line'
          ? await _collectLine(session, tools, i18n: workspace.commandLine.l10n)
          : await askDeclaredStep(session, tools),
    );
  } on Object {
    session.cancel();
  }
}

Future<CommandStep> _collectLine(
  CommandSession session,
  InteractionTools tools, {
  required AppLocalizations i18n,
}) async {
  final decl = session.step;
  final points = <Vec2>[];
  var closed = false;
  while (true) {
    final pick = await tools.pointOrKeyword(
      prompt: points.isEmpty
          ? i18n.prompt_specify_first_point
          : i18n.prompt_specify_next_point_esc,
      anchor: points.isEmpty ? null : points.last,
      keywords: [
        if (points.isNotEmpty) 'Undo',
        if (points.length >= 3) 'Close',
      ],
      markers: List.of(points),
    );
    if (pick == null) break;
    if (pick.isPoint) {
      points.add(pick.point!);
      continue;
    }
    if (pick.keyword?.toLowerCase() == 'undo') {
      if (points.isNotEmpty) points.removeLast();
      continue;
    }
    if (pick.keyword?.toLowerCase() == 'close') {
      if (points.length >= 3) closed = true;
      break;
    }
  }
  if (points.length < 2) return const CommandStep.cancel();
  return StepBuilder(session.spec, decl)
      .add(points.first)
      .add(points.last)
      .extra('vertices', List<Vec2>.unmodifiable(points))
      .extra('closed', closed)
      .build();
}
