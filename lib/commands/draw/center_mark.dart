import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'helpers.dart';

const _category = 'Draw';

const _spec = CommandSpec(
  id: 'draw.centerMark',
  title: 'Center Mark',
  category: _category,
  description:
      'Draws a centre mark on selected circles or arcs. A short cross '
      'sits on the centre; optional extensions continue past the '
      'circumference, the usual shop-drawing DIMCENTER.',
  aliases: ['dimcenter', 'centermark'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Circles or arcs to mark',
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'size',
      required: false,
      defaultValue: 2.5,
      description: 'Half-length of the centre cross',
    ),
    InputDecl(
      kind: InputKind.confirm,
      name: 'extend',
      required: false,
      defaultValue: true,
      description: 'Draw extension lines past the circumference',
    ),
  ],
);

class DrawCenterMarkCommand extends Command {
  const DrawCenterMarkCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  String? get icon => 'dimension';

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return const CommandResult.cancelled();
    final size = run.value<double>('size') ?? 2.5;
    final extend = run.value<bool>('extend') ?? true;
    final created = <CadEntity>[];
    for (final id in ids) {
      final entity = context.document.entity(id);
      if (entity == null) continue;
      final marks = DimensionOperations.centerMark(
        entity,
        props: EntityProps(layer: context.document.currentLayer),
        size: size,
        extend: extend,
      );
      if (marks != null) created.addAll(marks);
    }
    if (created.isEmpty) {
      return const CommandResult.failed(
        'Center mark needs a circle or an arc.',
      );
    }
    return commitDraw(context, 'Center Mark', created);
  }
}
