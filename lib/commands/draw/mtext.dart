import 'dart:math' as math;

import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import '../preview.dart';
import 'helpers.dart';

const _category = 'Draw';

const _spec = CommandSpec(
  id: 'draw.mtext',
  title: 'MText',
  category: _category,
  description:
      'Places multiline text. Newlines become \\P. Width 0 does not wrap. '
      'Justify is TL…BR or attachment 1–9 (1 is top-left).',
  aliases: ['mt', 'mtext'],
  inputs: [
    InputDecl(
      kind: InputKind.text,
      name: 'content',
      description: 'The text to place. Use \\P or a newline for a break.',
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'height',
      required: false,
      defaultValue: 2.5,
      description: 'Cap height in drawing units',
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'width',
      required: false,
      defaultValue: 0.0,
      description: 'Wrapping width. 0 means no wrap.',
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
      description: 'TL, TC, TR, ML, MC, MR, BL, BC, BR',
    ),
    InputDecl(
      kind: InputKind.integer,
      name: 'attachment',
      required: false,
      description: 'Attachment point 1–9',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'at',
      description: 'Attachment point',
    ),
  ],
);

class DrawMtextCommand extends Command {
  const DrawMtextCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  String? get icon => 'text';

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final raw = run.value<String>('content') ?? '';
    if (raw.isEmpty) {
      return const CommandResult.cancelled('No text was entered.');
    }
    final content = raw
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .replaceAll('\n', r'\P');
    final styleName = textStyleNameOfRun(run, session);
    final style = session.document.namedTextStyle(styleName);
    if (style == null) {
      return CommandResult.failed('There is no text style named "$styleName".');
    }
    final height = run.value<double>('height') ?? 2.5;
    if (height <= 0) {
      return const CommandResult.failed('Text height must be positive.');
    }
    final width = run.value<double>('width') ?? 0;
    if (width < 0) {
      return const CommandResult.failed('Text width cannot be negative.');
    }
    final rotationDegrees = run.value<double>('rotation') ?? 0;
    final rotation = rotationDegrees * math.pi / 180;
    final attachment = _mtextAttachment(run);
    if (attachment == null) {
      return const CommandResult.failed(
        'Justify must be TL…BR or attachment 1–9.',
      );
    }

    return commitDraw(session, run, 'MText', [
      MTextEntity(
        id: 0,
        props: EntityProps(layer: session.document.currentLayer),
        position: run.value<Vec2>('at')!,
        content: content,
        height: height,
        rotation: rotation,
        styleName: style.name,
        rectangleWidth: width,
        attachment: attachment,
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
    final raw = partial.value<String>('content') ?? '';
    if (raw.isEmpty) return null;
    final height = partial.value<double>('height') ?? 2.5;
    if (height <= 0) return null;
    final width = partial.value<double>('width') ?? 0;
    if (width < 0) return null;
    final attachment = _mtextAttachment(partial);
    if (attachment == null) return null;
    final requestedStyle = (partial.value<String>('style') ?? '').trim();
    final styleName = requestedStyle.isEmpty
        ? document.currentTextStyle
        : requestedStyle;
    final style = document.namedTextStyle(styleName);
    if (style == null) return null;
    final content = raw
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .replaceAll('\n', r'\P');
    final rotation = (partial.value<double>('rotation') ?? 0) * math.pi / 180;
    final ghost = MTextEntity(
      id: 0,
      position: Vec2.zero(),
      content: content,
      height: height,
      rotation: rotation,
      styleName: style.name,
      rectangleWidth: width,
      attachment: attachment,
    );
    final outlines = previewOutline(document, ghost);
    if (outlines.isEmpty) return null;
    return (cursor) => [for (final shape in outlines) shape.translated(cursor)];
  }
}

int? _mtextAttachment(CommandParams run) {
  final code = run.value<int>('attachment');
  if (code != null) {
    if (code < 1 || code > 9) return null;
    return code;
  }
  final justify = run.value<String>('justify')?.trim() ?? '';
  if (justify.isEmpty) return 1;
  final next = EditOperations.parseTextJustify(
    justify,
    currentH: TextHAlign.left,
    currentV: TextVAlign.top,
  );
  if (next == null) return null;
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
