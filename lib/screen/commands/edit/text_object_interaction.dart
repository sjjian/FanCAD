import '../../widgets/interaction/command_interaction_widget.dart';
import 'dart:math' as math;

import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../../commands/edit/helpers.dart';
import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// Select the text objects, then answer only the property named by `prompt`.
class TextObjectInteraction extends CommandInteractionWidget {
  const TextObjectInteraction(super.session, super.tools);

  @override
  CommandInteractionState<TextObjectInteraction> createState() => _TextObjectInteractionState();
}

class _TextObjectInteractionState extends CommandInteractionState<TextObjectInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    if (decl.name == 'ids') {
      return stepOf(prompts.selection(prompt: prompts.l10n.prompt_select_text_objects));
    }
    final promptKey = _fieldKey(values.value<String>('prompt') ?? '');
    if (promptKey != decl.name.toLowerCase()) return const CommandStep.skip();
    final first = _firstTarget(values, prompts);
    if (first == null) return const CommandStep.skip();
    final document = prompts.session.document;
    switch (decl.name) {
      case 'height':
        return stepOf(prompts.number(
          prompt: prompts.l10n.prompt_specify_new_height,
          defaultValue: textHeightOf(first) ?? 2.5,
        ));
      case 'justify':
        return stepOf(prompts.text(
          prompt: prompts.l10n.prompt_enter_justification,
          defaultValue: textJustifyKeyOf(first) ?? 'left',
        ));
      case 'rotation':
        return stepOf(prompts.number(
          prompt: prompts.l10n.prompt_specify_rotation_angle,
          defaultValue:
              (textRotationOf(first, document: document) ?? 0) * 180 / math.pi,
        ));
      case 'style':
        return stepOf(prompts.text(
          prompt: prompts.l10n.prompt_enter_text_style_name,
          defaultValue: textStyleNameOf(first) ?? document.currentTextStyle,
        ));
      case 'width':
        return stepOf(prompts.number(
          prompt: prompts.l10n.prompt_specify_column_width,
          defaultValue: textColumnWidthOf(first) ?? 0,
        ));
      case 'widthFactor':
        return stepOf(prompts.number(
          prompt: prompts.l10n.prompt_specify_width_factor,
          defaultValue: textWidthFactorOf(first) ?? 1,
        ));
      case 'oblique':
        return stepOf(prompts.number(
          prompt: prompts.l10n.prompt_specify_oblique,
          defaultValue: (textObliqueOf(first) ?? 0) * 180 / math.pi,
        ));
      default:
        return const CommandStep.skip();
    }
  }

  CadEntity? _firstTarget(CommandRun values, InteractionTools prompts) {
    final ids = values.value<List<int>>('ids') ?? const <int>[];
    for (final id in ids) {
      final entity = prompts.session.document.entity(id);
      if (entity != null && isTextEditTarget(entity)) return entity;
    }
    return null;
  }

  String _fieldKey(String raw) =>
      raw.trim().toLowerCase().replaceAll(RegExp(r'[\s_-]+'), '');
}
