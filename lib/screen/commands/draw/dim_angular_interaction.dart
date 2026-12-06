import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../../commands/draw/dim_angular.dart';
import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// Arc, two lines or three points — whichever the picks lead to — then the
/// dimension arc.
class DimAngularInteraction extends CommandInteractionWidget {
  const DimAngularInteraction(super.session, super.tools);

  @override
  CommandInteractionState<DimAngularInteraction> createState() => _DimAngularInteractionState();
}

class _DimAngularInteractionState extends CommandInteractionState<DimAngularInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'arc':
        if (values.has('firstLine') ||
            values.has('vertex') ||
            values.has('first')) {
          return StepBuilder(widget.session.spec, decl).add(null).build();
        }
        final ids = await prompts.selection(
          prompt: prompts.l10n.prompt_select_arc_or_first_line,
          single: true,
          clearFirst: true,
        );
        if (ids == null) return const CommandStep.cancel();
        final entity = prompts.session.document.entity(ids.first);
        if (entity is ArcEntity) return StepBuilder(widget.session.spec, decl).add(entity.id).build();
        return StepBuilder(widget.session.spec, decl).add(null).extra('firstPick', entity?.id).build();
      case 'firstLine':
        if (values.has('arc') || values.has('vertex')) {
          return StepBuilder(widget.session.spec, decl).add(null).build();
        }
        final firstPick = values.extra<int>('firstPick');
        if (firstPick != null) return StepBuilder(widget.session.spec, decl).add(firstPick).build();
        final ids = await prompts.selection(
          prompt: prompts.l10n.prompt_select_arc_or_first_line,
          single: true,
          clearFirst: true,
        );
        return ids == null ? const CommandStep.cancel() : StepBuilder(widget.session.spec, decl).add(ids.first).build();
      case 'secondLine':
        if (values.has('arc') ||
            values.has('vertex') ||
            values.value<int>('firstLine') == null) {
          return StepBuilder(widget.session.spec, decl).add(null).build();
        }
        final ids = await prompts.selection(
          prompt: prompts.l10n.prompt_select_second_line,
          single: true,
          clearFirst: true,
        );
        return ids == null ? const CommandStep.cancel() : StepBuilder(widget.session.spec, decl).add(ids.first).build();
      case 'vertex':
        if (values.has('arc') ||
            (values.value<int>('firstLine') != null &&
                values.value<int>('secondLine') != null)) {
          return StepBuilder(widget.session.spec, decl).add(null).build();
        }
        return stepOf(prompts.point(prompt: prompts.l10n.prompt_specify_vertex));
      case 'first':
        if (values.value<Vec2>('vertex') == null) return StepBuilder(widget.session.spec, decl).add(null).build();
        return stepOf(prompts.point(
          prompt: prompts.l10n.prompt_specify_first_ray_point,
          anchor: values.value<Vec2>('vertex'),
        ));
      case 'second':
        if (values.value<Vec2>('vertex') == null) return StepBuilder(widget.session.spec, decl).add(null).build();
        return stepOf(prompts.point(
          prompt: prompts.l10n.prompt_specify_second_ray_point,
          anchor: values.value<Vec2>('first'),
        ));
      case 'dimLine':
        return _dimLine(values, prompts);
      case 'style':
        return StepBuilder(widget.session.spec, decl).add('').build();
      default:
        return const CommandStep.cancel();
    }
  }

  Future<CommandStep> _dimLine(
    CommandRun values,
    InteractionTools prompts,
  ) async {
    final document = prompts.session.document;
    final arcId = values.value<int>('arc');
    if (arcId != null) {
      final arc = document.entity(arcId);
      if (arc is! ArcEntity) return const CommandStep.cancel();
      return stepOf(prompts.point(
        prompt: prompts.l10n.prompt_specify_dim_arc,
        anchor: arc.center,
        markers: [arc.center, arc.startPoint, arc.endPoint],
        preview: (cursor) =>
            dimAngularOverlay(arc.center, arc.startPoint, arc.endPoint, cursor),
      ));
    }
    final firstLineId = values.value<int>('firstLine');
    final secondLineId = values.value<int>('secondLine');
    if (firstLineId != null && secondLineId != null) {
      final first = document.entity(firstLineId);
      final second = document.entity(secondLineId);
      if (first is! LineEntity || second is! LineEntity) return const CommandStep.cancel();
      final vertex = Intersect.lineLine(
        first.start,
        first.end,
        second.start,
        second.end,
      );
      if (vertex == null) return const CommandStep.cancel();
      return stepOf(prompts.point(
        prompt: prompts.l10n.prompt_specify_dim_arc,
        anchor: vertex,
        markers: [vertex],
        preview: (cursor) => dimAngularFromLinesOverlay(first, second, cursor),
      ));
    }
    final vertex = values.value<Vec2>('vertex');
    final first = values.value<Vec2>('first');
    final second = values.value<Vec2>('second');
    if (vertex == null || first == null || second == null) return const CommandStep.cancel();
    return stepOf(prompts.point(
      prompt: prompts.l10n.prompt_specify_dim_arc,
      anchor: vertex,
      markers: [vertex, first, second],
      preview: (cursor) => dimAngularOverlay(vertex, first, second, cursor),
    ));
  }
}
