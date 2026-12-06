import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../../commands/draw/helpers.dart';
import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// The two origins (or a line), then a dimension-line point that previews the
/// extension lines.
class DimLinearInteraction extends CommandInteractionWidget {
  const DimLinearInteraction(super.session, super.tools, {this.aligned = false});

  final bool aligned;

  @override
  CommandInteractionState<DimLinearInteraction> createState() =>
      _DimLinearInteractionState();
}

/// The same flow with the aligned dimension preview.
class DimAlignedInteraction extends DimLinearInteraction {
  const DimAlignedInteraction(super.session, super.tools) : super(aligned: true);
}

class _DimLinearInteractionState extends CommandInteractionState<DimLinearInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
  switch (decl.name) {
    case 'target':
      if (values.has('first')) return StepBuilder(widget.session.spec, decl).add(null).build();
      final selected = prompts.session.selection.ids;
      final line = selected.length == 1
          ? prompts.session.document.entity(selected.first)
          : null;
      return StepBuilder(widget.session.spec, decl).add(line is LineEntity ? line.id : null).build();
    case 'first':
      if (values.value<int>('target') != null) return StepBuilder(widget.session.spec, decl).add(null).build();
      return stepOf(prompts.point(
        prompt: prompts.l10n.prompt_specify_first_ext_origin,
      ));
    case 'second':
      if (values.value<int>('target') != null) return StepBuilder(widget.session.spec, decl).add(null).build();
      return stepOf(prompts.point(
        prompt: prompts.l10n.prompt_specify_second_ext_origin,
        anchor: values.value<Vec2>('first'),
      ));
    case 'dimLine':
      final origins = _origins(values, prompts);
      if (origins == null) return const CommandStep.cancel();
      return stepOf(prompts.point(
        prompt: prompts.l10n.prompt_specify_dim_line,
        anchor: origins.$1.lerp(origins.$2, 0.5),
        preview: (cursor) => widget.aligned
            ? dimAlignedOverlay(origins.$1, origins.$2, cursor)
            : dimLinearOverlay(origins.$1, origins.$2, cursor),
      ));
    case 'style':
      return StepBuilder(widget.session.spec, decl).add('').build();
    default:
      return const CommandStep.cancel();
  }
}
}

(Vec2, Vec2)? _origins(CommandRun values, InteractionTools prompts) {
  final targetId = values.value<int>('target');
  if (targetId != null) {
    final target = prompts.session.document.entity(targetId);
    if (target is LineEntity) return (target.start, target.end);
    return null;
  }
  final first = values.value<Vec2>('first');
  final second = values.value<Vec2>('second');
  if (first == null || second == null) return null;
  return (first, second);
}
