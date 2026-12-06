import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import '../preview.dart';
import 'helpers.dart';

const _category = 'Draw';

const _spec = CommandSpec(
  id: 'draw.attdef',
  title: 'Attribute Definition',
  category: _category,
  description:
      'Places an attribute definition. Include it in a BLOCK so INSERT '
      'and ATTEDIT can fill the tag — title blocks and schedules.',
  aliases: ['att', 'attdef'],
  inputs: [
    InputDecl(kind: InputKind.text, name: 'tag', description: 'Attribute tag'),
    InputDecl(
      kind: InputKind.text,
      name: 'prompt',
      required: false,
      description: 'Prompt shown on INSERT',
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'value',
      required: false,
      description: 'Default value',
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'height',
      required: false,
      defaultValue: 2.5,
      description: 'Cap height in drawing units',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'at',
      description: 'Insertion point',
    ),
  ],
);

class DrawAttdefCommand extends Command {
  const DrawAttdefCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  String? get icon => 'text';

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final tag = (run.value<String>('tag') ?? '').trim();
    if (tag.isEmpty) {
      return const CommandResult.failed('An attribute needs a tag.');
    }
    final prompt = (run.value<String>('prompt') ?? tag).trim();
    final value = run.value<String>('value') ?? '';
    final height = run.value<double>('height') ?? 2.5;
    return commitDraw(session, run, 'Attdef', [
      AttdefEntity(
        id: 0,
        props: EntityProps(layer: session.document.currentLayer),
        position: run.value<Vec2>('at')!,
        tag: tag,
        prompt: prompt,
        defaultValue: value,
        height: height,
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
    final tag = (partial.value<String>('tag') ?? '').trim();
    if (tag.isEmpty) return null;
    final height = partial.value<double>('height') ?? 2.5;
    if (height <= 0) return null;
    final ghost = AttdefEntity(
      id: 0,
      position: Vec2.zero(),
      tag: tag,
      prompt: (partial.value<String>('prompt') ?? tag).trim(),
      defaultValue: partial.value<String>('value') ?? '',
      height: height,
    );
    final outlines = previewOutline(document, ghost);
    if (outlines.isEmpty) return null;
    return (cursor) => [for (final shape in outlines) shape.translated(cursor)];
  }
}
