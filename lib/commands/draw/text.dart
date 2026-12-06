import 'dart:math' as math;

import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import '../preview.dart';
import 'helpers.dart';

const _category = 'Draw';

const _spec = CommandSpec(
  id: 'draw.text',
  title: 'Text',
  category: _category,
  description:
      'Places a single line of text. Style defaults to the current '
      'TEXTSTYLE. Justify is Left, Center, Right or a corner code such as TL.',
  aliases: ['t', 'text', 'dtext'],
  inputs: [
    InputDecl(
      kind: InputKind.text,
      name: 'content',
      description: 'The text to place',
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'height',
      required: false,
      defaultValue: 2.5,
      description: 'Cap height in drawing units',
    ),
    InputDecl(
      kind: InputKind.angle,
      name: 'rotation',
      required: false,
      defaultValue: 0.0,
      description: 'Rotation in degrees',
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'style',
      required: false,
      description: 'Text style. Defaults to the current TEXTSTYLE.',
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'justify',
      required: false,
      description: 'Left, Center, Right, TL, TC, TR, ML, MC, MR, BL, BC, BR',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'at',
      description: 'Insertion point',
    ),
  ],
);

class DrawTextCommand extends Command {
  const DrawTextCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  String? get icon => 'text';

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final content = run.value<String>('content') ?? '';
    if (content.isEmpty) {
      return const CommandResult.cancelled('No text was entered.');
    }
    final styleName = textStyleNameOfRun(run, session);
    final style = session.document.namedTextStyle(styleName);
    if (style == null) {
      return CommandResult.failed('There is no text style named "$styleName".');
    }
    final align = _textAlign(run.value<String>('justify')?.trim() ?? '');
    if (align == null) {
      return const CommandResult.failed(
        'Justify must be Left, Center, Right or a corner code such as TL.',
      );
    }
    final height = run.value<double>('height') ?? 2.5;
    if (height <= 0) {
      return const CommandResult.failed('Text height must be positive.');
    }
    final rotationDegrees = run.value<double>('rotation') ?? 0;
    final rotation = rotationDegrees * math.pi / 180;

    return commitDraw(session, run, 'Text', [
      TextEntity(
        id: 0,
        props: EntityProps(layer: session.document.currentLayer),
        position: run.value<Vec2>('at')!,
        content: content,
        height: height,
        rotation: rotation,
        styleName: style.name,
        hAlign: align.h,
        vAlign: align.v,
      ),
    ]);
  }

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) {
    if (current.name != 'at') return null;
    final content = partial.value<String>('content') ?? '';
    if (content.isEmpty) return null;
    final height = partial.value<double>('height') ?? 2.5;
    if (height <= 0) return null;
    final align = _textAlign(partial.value<String>('justify')?.trim() ?? '');
    if (align == null) return null;
    final requestedStyle = (partial.value<String>('style') ?? '').trim();
    final styleName = requestedStyle.isEmpty
        ? document.currentTextStyle
        : requestedStyle;
    final style = document.namedTextStyle(styleName);
    if (style == null) return null;
    final rotation = (partial.value<double>('rotation') ?? 0) * math.pi / 180;
    final ghost = TextEntity(
      id: 0,
      position: Vec2.zero(),
      content: content,
      height: height,
      rotation: rotation,
      styleName: style.name,
      hAlign: align.h,
      vAlign: align.v,
    );
    final outlines = previewOutline(document, ghost);
    if (outlines.isEmpty) return null;
    return (cursor) => [for (final shape in outlines) shape.translated(cursor)];
  }
}

({TextHAlign h, TextVAlign v})? _textAlign(String justify) {
  if (justify.isEmpty) {
    return (h: TextHAlign.left, v: TextVAlign.baseline);
  }
  final key = justify.toLowerCase().replaceAll(RegExp(r'[\s_-]+'), '');
  if (const {'a', 'align', 'aligned', 'f', 'fit'}.contains(key)) {
    return null;
  }
  return EditOperations.parseTextJustify(
    justify,
    currentH: TextHAlign.left,
    currentV: TextVAlign.baseline,
  );
}
