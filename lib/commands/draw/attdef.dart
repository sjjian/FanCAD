import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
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
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final tag = (run.value<String>('tag') ?? '').trim();
    if (tag.isEmpty) {
      return const CommandResult.failed('An attribute needs a tag.');
    }
    final prompt = (run.value<String>('prompt') ?? tag).trim();
    final value = run.value<String>('value') ?? '';
    final height = run.value<double>('height') ?? 2.5;
    return commitDraw(context, 'Attdef', [
      AttdefEntity(
        id: 0,
        props: EntityProps(layer: context.document.currentLayer),
        position: run.value<Vec2>('at')!,
        tag: tag,
        prompt: prompt,
        defaultValue: value,
        height: height,
      ),
    ]);
  }
}
