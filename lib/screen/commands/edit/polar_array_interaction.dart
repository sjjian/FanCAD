import '../../widgets/interaction/command_interaction_widget.dart';
import 'dart:math' as math;

import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../../commands/edit/helpers.dart';
import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

class PolarArrayInteraction extends CommandInteractionWidget {
  const PolarArrayInteraction(super.session, super.tools);

  @override
  CommandInteractionState<PolarArrayInteraction> createState() => _PolarArrayInteractionState();
}

class _PolarArrayInteractionState extends CommandInteractionState<PolarArrayInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'ids':
        return stepOf(prompts.selection(
          prompt: prompts.l10n.prompt_select_objects_to_array,
        ));
      case 'count':
        return stepOf(prompts.integer(
          prompt: prompts.l10n.prompt_enter_items,
          defaultValue: 6,
        ));
      case 'fillAngle':
        return stepOf(prompts.number(
          prompt: prompts.l10n.prompt_enter_fill_angle,
          defaultValue: 360,
        ));
      case 'rotateItems':
        return StepBuilder(widget.session.spec, decl).add(true).build();
      case 'center':
        return _center(values, prompts);
      default:
        return const CommandStep.cancel();
    }
  }

  Future<CommandStep> _center(CommandRun values, InteractionTools prompts) async {
    final ids = values.value<List<int>>('ids') ?? const <int>[];
    final count = values.value<int>('count') ?? 6;
    final fill = values.value<double>('fillAngle') ?? 360;
    final rotate = values.value<bool>('rotateItems') ?? true;
    final fullCircle = (fill.abs() - 360).abs() < 1e-6;
    final step = (fill * math.pi / 180) / (fullCircle ? count : count - 1);
    final document = prompts.session.document;
    var box = const Bounds2.empty();
    for (final id in ids) {
      final entity = document.entity(id);
      if (entity != null) box = box.union(document.boundsOfEntity(entity));
    }
    final centroid = box.isEmpty ? const Vec2.zero() : box.center;
    return stepOf(prompts.point(
      prompt: prompts.l10n.prompt_specify_center_point,
      preview: (cursor) {
        final radius = cursor.distanceTo(centroid);
        final matrix = rotate
            ? Mat3.rotationAbout(step, cursor)
            : Mat3.translation(
                centroid.rotated(step, cursor).x - centroid.x,
                centroid.rotated(step, cursor).y - centroid.y,
              );
        return [
          OverlayArc(center: cursor, radius: radius <= 0 ? 1 : radius),
          if (ids.length <= 20)
            for (final id in ids)
              if (document.entity(id) case final CadEntity entity)
                for (final shape in editOutline(document, entity))
                  shape.transformed(matrix),
        ];
      },
    ));
  }
}
