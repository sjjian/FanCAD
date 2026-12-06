import '../../widgets/interaction/command_interaction_widget.dart';
import 'dart:math' as math;

import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// Multiline content, style/height defaults, then an attachment point whose
/// box follows the cursor.
class MtextInteraction extends CommandInteractionWidget {
  const MtextInteraction(super.session, super.tools);

  @override
  CommandInteractionState<MtextInteraction> createState() => _MtextInteractionState();
}

class _MtextInteractionState extends CommandInteractionState<MtextInteraction> {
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
      case 'width':
        return StepBuilder(widget.session.spec, decl).add(0.0).build();
      case 'rotation':
        return StepBuilder(widget.session.spec, decl).add(0.0).build();
      case 'style':
        return StepBuilder(widget.session.spec, decl).add('').build();
      case 'justify':
        return StepBuilder(widget.session.spec, decl).add('').build();
      case 'attachment':
        return StepBuilder(widget.session.spec, decl).add(_attachment(values)).build();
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
    final raw = values.value<String>('content') ?? '';
    final content = raw
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .replaceAll('\n', r'\P');
    final height = values.value<double>('height') ?? 2.5;
    final width = values.value<double>('width') ?? 0;
    final rotation =
        (values.value<double>('rotation') ?? 0) * math.pi / 180;
    return stepOf(prompts.point(
      prompt: prompts.l10n.prompt_specify_attachment_point,
      preview: (cursor) {
        final box = TextGeometry(
          text: stripMTextFormatting(content),
          origin: cursor,
          height: height,
          rotation: rotation,
          styleName: _styleName(values, prompts),
          rectangleWidth: width,
          isMultiline: true,
        ).estimatedBounds();
        return box.isEmpty
            ? const <OverlayShape>[]
            : [OverlayRect(box.min, box.max)];
      },
    ));
  }

  int _attachment(CommandRun values) {
    final code = values.value<int>('attachment');
    if (code != null && code >= 1 && code <= 9) return code;
    final justify = values.value<String>('justify')?.trim() ?? '';
    if (justify.isEmpty) return 1;
    final next = EditOperations.parseTextJustify(
      justify,
      currentH: TextHAlign.left,
      currentV: TextVAlign.top,
    );
    if (next == null) return 1;
    final h = switch (next.h) {
      TextHAlign.right => 2,
      TextHAlign.center || TextHAlign.middle || TextHAlign.fit => 1,
      _ => 0,
    };
    final v = switch (next.v) {
      TextVAlign.top => 0,
      TextVAlign.middle => 1,
      _ => 2,
    };
    return 1 + v * 3 + h;
  }
}

String _styleName(CommandRun values, InteractionTools prompts) {
  final name = values.value<String>('style')?.trim() ?? '';
  return name.isEmpty ? prompts.session.document.currentTextStyle : name;
}
