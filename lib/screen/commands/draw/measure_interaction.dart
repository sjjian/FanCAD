import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// Pick the object, then a spacing whose markers follow the cursor.
///
/// The starting point is the last pick, or the object's nearer end when the
/// pointer has not been used yet. It is filled without asking.
class MeasureInteraction extends CommandInteractionWidget {
  const MeasureInteraction(super.session, super.tools);

  @override
  CommandInteractionState<MeasureInteraction> createState() => _MeasureInteractionState();
}

class _MeasureInteractionState extends CommandInteractionState<MeasureInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'target':
        final ids = await prompts.selection(
          prompt: prompts.l10n.prompt_select_object_to_measure,
          single: true,
          clearFirst: true,
        );
        return ids == null ? const CommandStep.cancel() : StepBuilder(widget.session.spec, decl).add(ids.first).build();
      case 'spacing':
        final targetId = values.value<int>('target');
        final target = targetId == null
            ? null
            : prompts.session.document.entity(targetId);
        if (target == null) return const CommandStep.cancel();
        final pick = _pickFor(values, prompts, target);
        final spacing = await prompts.distance(
          prompt: prompts.l10n.prompt_specify_segment_length,
          anchor: pick,
          markers: [pick],
          preview: (cursor) {
            final spacing = pick.distanceTo(cursor);
            if (spacing <= 0) return const <OverlayShape>[];
            return [
              for (final at in _measured(target, spacing, pick))
                OverlayPoint(at),
            ];
          },
        );
        if (spacing == null) return const CommandStep.cancel();
        return StepBuilder(widget.session.spec, decl).add(spacing).extra('pick', pick).build();
      case 'pick':
        final targetId = values.value<int>('target');
        final target = targetId == null
            ? null
            : prompts.session.document.entity(targetId);
        if (target == null) return const CommandStep.cancel();
        return StepBuilder(widget.session.spec, decl).add(values.extra<Vec2>('pick') ?? _pickFor(values, prompts, target),).build();
      default:
        return const CommandStep.cancel();
    }
  }

  Vec2 _pickFor(
    CommandRun values,
    InteractionTools prompts,
    CadEntity target,
  ) =>
      values.value<Vec2>('pick') ??
      prompts.lastPick ??
      switch (target) {
        LineEntity(:final start) => start,
        PolylineEntity() => target.vertexAt(0),
        ArcEntity(:final startPoint) => startPoint,
        CircleEntity(:final center) => center,
        _ => const Vec2(0, 0),
      };

  List<Vec2> _measured(CadEntity target, double spacing, Vec2 pick) =>
      switch (target) {
        LineEntity() => EditOperations.measureLine(target, spacing, pick),
        PolylineEntity() => EditOperations.measurePolyline(
          target,
          spacing,
          pick,
        ),
        ArcEntity() => EditOperations.measureArc(target, spacing, pick),
        CircleEntity() => EditOperations.measureCircle(target, spacing, pick),
        _ => const <Vec2>[],
      };
}
