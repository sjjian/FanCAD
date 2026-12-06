import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../../commands/draw/dim_continue.dart';
import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// Choose the dimension to extend, then walk next origins until Enter.
class DimContinueInteraction extends CommandInteractionWidget {
  const DimContinueInteraction(super.session, super.tools);

  @override
  CommandInteractionState<DimContinueInteraction> createState() =>
      _DimContinueInteractionState();
}

/// The same collection for the baseline variant.
class DimBaselineInteraction extends DimContinueInteraction {
  const DimBaselineInteraction(super.session, super.tools);
}

class _DimContinueInteractionState extends CommandInteractionState<DimContinueInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
  switch (decl.name) {
    case 'base':
      final selected = prompts.session.selection.ids;
      for (final id in selected) {
        final dim = continuableDimension(prompts.session.document.entity(id));
        if (dim != null) return StepBuilder(widget.session.spec, decl).add(dim.id).build();
      }
      final ids = await prompts.selection(
        prompt: prompts.l10n.prompt_select_linear_aligned_dim,
        single: true,
        clearFirst: true,
      );
      if (ids == null) return const CommandStep.cancel();
      return StepBuilder(widget.session.spec, decl).add(ids.first).build();
    case 'next':
      if (values.has('points')) return StepBuilder(widget.session.spec, decl).add(null).build();
      return _walk(
        widget.session.spec,
        decl,
        values,
        prompts,
        spacing: values.value<double>('spacing'),
      );
    case 'points':
      return StepBuilder(widget.session.spec, decl).add(null).build();
    case 'spacing':
      return StepBuilder(widget.session.spec, decl).add(8.0).build();
    default:
      return const CommandStep.cancel();
  }
}
}

Future<CommandStep> _walk(
  CommandSpec spec,
  InputDecl decl,
  CommandRun values,
  InteractionTools prompts, {
  required double? spacing,
}) async {
  final baseId = values.value<int>('base');
  final base = baseId == null
      ? null
      : continuableDimension(prompts.session.document.entity(baseId));
  if (base == null) return const CommandStep.cancel();
  final origins = <Vec2>[];
  var current = base;
  while (true) {
    final anchor = spacing == null
        ? current.definitionPoints[1]
        : current.definitionPoints[0];
    final pick = await prompts.pointOrKeyword(
      prompt: spacing == null
          ? prompts.l10n.prompt_specify_next_ext_origin
          : prompts.l10n.prompt_specify_second_ext_origin_alt,
      anchor: anchor,
      keywords: const [],
      markers: [anchor],
      preview: (cursor) => spacing == null
          ? dimContinueOverlay(current, cursor)
          : dimBaselineOverlay(current, cursor, spacing),
    );
    if (pick == null || !pick.isPoint) break;
    final origin = pick.point!;
    final next = spacing == null
        ? DimensionOperations.continueDimension(current, origin)
        : DimensionOperations.baselineDimension(
            current,
            origin,
            spacing: spacing,
          );
    if (next == null) break;
    origins.add(origin);
    current = next;
  }
  return StepBuilder(spec, decl).extra('origins', origins).add(null).build();
}
