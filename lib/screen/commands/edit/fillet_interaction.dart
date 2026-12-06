import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// Radius, first object, then a second line — or a vertex choice when the
/// first object is a polyline or region.
class FilletInteraction extends CommandInteractionWidget {
  const FilletInteraction(super.session, super.tools, {this.chamfer = false});

  final bool chamfer;

  @override
  CommandInteractionState<FilletInteraction> createState() =>
      _FilletInteractionState();
}

/// The same flow with chamfer wording and distances.
class ChamferInteraction extends FilletInteraction {
  const ChamferInteraction(super.session, super.tools) : super(chamfer: true);
}

class _FilletInteractionState extends CommandInteractionState<FilletInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
  switch (decl.name) {
    case 'radius':
      return stepOf(prompts.number(
        prompt: prompts.l10n.prompt_specify_fillet_radius,
        defaultValue: 0,
      ));
    case 'dist1':
      return stepOf(prompts.number(
        prompt: prompts.l10n.prompt_specify_first_chamfer,
        defaultValue: 0,
      ));
    case 'dist2':
      return stepOf(prompts.number(
        prompt: prompts.l10n.prompt_specify_second_chamfer,
        defaultValue: values.value<double>('dist1') ?? 0,
      ));
    case 'all':
      return const CommandStep.skip();
    case 'first':
      return _first(
        widget.session.spec,
        decl,
        values,
        prompts,
        chamfer: widget.chamfer,
      );
    case 'second':
      final firstId = values.value<int>('first');
      final first = firstId == null
          ? null
          : prompts.session.document.entity(firstId);
      if (first is PolylineEntity || first is RegionEntity) {
        return const CommandStep.skip();
      }
      final ids = await prompts.selection(
        prompt: prompts.l10n.prompt_select_second_line,
        single: true,
        clearFirst: true,
      );
      return ids == null ? const CommandStep.cancel() : StepBuilder(widget.session.spec, decl).add(ids.first).build();
    default:
      return const CommandStep.skip();
  }
}
}

Future<CommandStep> _first(
  CommandSpec spec,
  InputDecl decl,
  CommandRun values,
  InteractionTools prompts, {
  required bool chamfer,
}) async {
  final ids = await prompts.selection(
    prompt: prompts.l10n.prompt_select_first_object,
    single: true,
    clearFirst: true,
  );
  if (ids == null) return const CommandStep.cancel();
  final entity = prompts.session.document.entity(ids.first);
  final needsVertex = entity is PolylineEntity || entity is RegionEntity;
  if (!needsVertex || values.has('all') || values.has('pick1')) {
    return StepBuilder(spec, decl).add(ids.first).build();
  }
  final choice = await prompts.keyword(
    prompt: chamfer
        ? prompts.l10n.prompt_chamfer_vertex_all
        : prompts.l10n.prompt_fillet_vertex_all,
    options: const ['Vertex', 'All'],
    defaultValue: 'Vertex',
  );
  if (choice == 'All') {
    return StepBuilder(spec, decl).add(ids.first).extra('autoAll', true).build();
  }
  final pick = await prompts.point(
    prompt: chamfer
        ? prompts.l10n.prompt_specify_vertex_to_bevel
        : prompts.l10n.prompt_specify_vertex_to_round,
  );
  if (pick == null) return const CommandStep.cancel();
  return StepBuilder(spec, decl).add(ids.first).extra('pickChoice', pick).build();
}
