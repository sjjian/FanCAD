import '../../widgets/interaction/command_interaction_widget.dart';
import 'dart:math' as math;

import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// Text first, then an insertion point whose box follows the cursor.
class TextInteraction extends CommandInteractionWidget {
  const TextInteraction(super.session, super.tools);

  @override
  CommandInteractionState<TextInteraction> createState() => _TextInteractionState();
}

class _TextInteractionState extends CommandInteractionState<TextInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'content':
        return stepOf(prompts.text(prompt: prompts.l10n.prompt_enter_text));
      case 'height':
        final style = prompts.session.document.namedTextStyle(
          _styleName(values, prompts),
        );
        return stepOf(prompts.number(
          prompt: prompts.l10n.prompt_specify_height,
          defaultValue: style != null && style.height > 0 ? style.height : 2.5,
        ));
      case 'rotation':
        return StepBuilder(widget.session.spec, decl).add(0.0).build();
      case 'style':
        return StepBuilder(widget.session.spec, decl).add('').build();
      case 'justify':
        return StepBuilder(widget.session.spec, decl).add('').build();
      case 'at':
        return _point(values, prompts);
      default:
        return const CommandStep.cancel();
    }
  }

  Future<CommandStep> _point(
    CommandRun values,
    InteractionTools prompts,
  ) async {
    final content = values.value<String>('content') ?? '';
    final height = values.value<double>('height') ?? 2.5;
    final rotation =
        (values.value<double>('rotation') ?? 0) * math.pi / 180;
    final align = EditOperations.parseTextJustify(
      values.value<String>('justify') ?? '',
      currentH: TextHAlign.left,
      currentV: TextVAlign.baseline,
    );
    return stepOf(prompts.point(
      prompt: prompts.l10n.prompt_specify_insertion_point,
      preview: (cursor) {
        final box = TextGeometry(
          text: content,
          origin: cursor,
          height: height,
          rotation: rotation,
          styleName: _styleName(values, prompts),
          hAlign: align?.h ?? TextHAlign.left,
          vAlign: align?.v ?? TextVAlign.baseline,
        ).estimatedBounds();
        return box.isEmpty
            ? const <OverlayShape>[]
            : [OverlayRect(box.min, box.max)];
      },
    ));
  }
}

String _styleName(CommandRun values, InteractionTools prompts) {
  final name = values.value<String>('style')?.trim() ?? '';
  return name.isEmpty ? prompts.session.document.currentTextStyle : name;
}
