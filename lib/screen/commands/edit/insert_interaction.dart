import '../../widgets/interaction/command_interaction_widget.dart';
import 'dart:math' as math;

import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';
import '../../../models/command_interaction.dart';

import '../../../commands/command_base.dart';
import '../../../commands/edit/helpers.dart';
import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// Block name, then one or many insertion points with a ghost preview.
class InsertInteraction extends CommandInteractionWidget {
  const InsertInteraction(super.session, super.tools);

  @override
  CommandInteractionState<InsertInteraction> createState() => _InsertInteractionState();
}

class _InsertInteractionState extends CommandInteractionState<InsertInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'name':
        final l10n = prompts.l10n;
        return stepOf(
          prompts.text(
            prompt: l10n.prompt_enter_block_name,
            candidates: blockCandidatesFor(
              prompts.session.document,
              prompts.session.selection.ids,
              l10n,
            ),
            validator: (raw) =>
                insertableBlock(prompts.session.document, raw) == null
                ? InputValidation.reject(l10n.block_missing(raw))
                : InputValidation.accept(raw),
          ),
        );
      case 'at':
        if (values.has('points')) return const CommandStep.skip();
        final points = await _pickPoints(values, prompts);
        if (points.isEmpty) return const CommandStep.cancel();
        return StepBuilder(widget.session.spec, decl).add(points.first).extra('insertPoints', points).build();
      case 'points':
        if (values.has('at') ||
            values.extra<List<Vec2>>('insertPoints') != null) {
          return StepBuilder(widget.session.spec, decl).add(null).build();
        }
        final points = await _pickPoints(values, prompts);
        return StepBuilder(widget.session.spec, decl).add(points.isEmpty ? null : points).build();
      default:
        return const CommandStep.skip();
    }
  }

  Future<List<Vec2>> _pickPoints(
    CommandRun values,
    InteractionTools prompts,
  ) async {
    final name = values.value<String>('name') ?? '';
    final block = insertableBlock(prompts.session.document, name);
    final scale = values.value<double>('scale') ?? 1;
    final rotation =
        (values.value<double>('rotation') ?? 0) * math.pi / 180;
    final ghost = block == null
        ? const <OverlayShape>[]
        : editOutline(
            prompts.session.document,
            InsertEntity(
              id: 0,
              blockName: block.name,
              position: Vec2.zero(),
              scale: Vec2(scale, scale),
              rotation: rotation,
            ),
          );
    List<OverlayShape> preview(Vec2 cursor) => [
      OverlayPoint(cursor),
      for (final shape in ghost) shape.translated(cursor),
    ];

    var multiple = false;
    final points = <Vec2>[];
    while (points.isEmpty) {
      final pick = await prompts.pointOrKeyword(
        prompt: multiple
            ? prompts.l10n.prompt_specify_insertion_point
            : prompts.l10n.prompt_specify_insertion_point_or,
        keywords: multiple ? const [] : const ['Multiple'],
        preview: preview,
      );
      if (pick == null) return const <Vec2>[];
      if (pick.keyword == 'Multiple') {
        multiple = true;
        continue;
      }
      if (pick.point case final point?) points.add(point);
    }
    if (!multiple) return points;
    while (true) {
      final next = await prompts.pointOrKeyword(
        prompt: prompts.l10n.prompt_specify_next_insertion_esc,
        preview: preview,
      );
      if (next == null || !next.isPoint) break;
      points.add(next.point!);
    }
    return points;
  }
}
