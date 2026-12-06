import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:flutter/widgets.dart';

import '../../../services/command/command_session.dart';
import '../../widgets/interaction/canvas_pickers.dart';

/// Line collects vertices until Finish, Close or Escape.
///
/// The run, its canvas tool, Undo and Close all belong to
/// [CanvasPointRunPicker]; this widget only decides how a finished run maps
/// onto the command's declared inputs. A tool call that supplies `start` and
/// `end` never reaches this.
class LineInteraction extends StatelessWidget {
  const LineInteraction(this.session, this.host, {super.key});

  final CommandSession session;
  final CanvasInteractionHost host;

  @override
  Widget build(BuildContext context) {
    return CanvasPointRunPicker(
      tools: host.tools,
      initialPoints: _initialPoints(),
      firstPrompt: host.l10n.prompt_specify_first_point,
      nextPrompt: host.l10n.prompt_specify_next_point_esc,
      undoLabel: host.l10n.undo,
      closeLabel: host.l10n.close,
      finishLabel: host.l10n.finish,
      onPointsChanged: host.onPointsCollected,
      onDone: _submit,
    );
  }

  /// Points the caller already supplied before the interaction started.
  List<Vec2> _initialPoints() => [
    ?session.values.value<Vec2>('start'),
    ?session.values.value<Vec2>('end'),
  ];

  void _submit(CanvasPointRun? run) {
    if (run == null) {
      session.submit(const CommandStep.cancel());
      return;
    }
    final points = run.points;
    final values = <String, Object?>{};
    final pointInputs = [
      for (final input in session.spec.inputs)
        if (input.kind == InputKind.point) input,
    ];
    for (var i = 0; i < pointInputs.length; i++) {
      values[pointInputs[i].name] = i == 0 ? points.first : points.last;
    }
    session.submit(
      CommandStep.values(values, {
        'vertices': List<Vec2>.unmodifiable(points),
        'closed': run.closed,
      }),
    );
  }
}
