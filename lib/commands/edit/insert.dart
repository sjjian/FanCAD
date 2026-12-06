import 'dart:math' as math;

import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'helpers.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.insert',
  title: 'Insert',
  category: _category,
  description:
      'Places a reference to a named block at the picked point. Scale is '
      'uniform; rotation is in degrees. Choose Multiple to keep placing, or '
      'pass a points array to stamp the same block at several locations.',
  aliases: ['i', 'insert'],
  inputs: [
    InputDecl(
      kind: InputKind.text,
      name: 'name',
      description: 'Block to insert',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'at',
      required: false,
      description: 'Insertion point',
    ),
    InputDecl(
      kind: InputKind.points,
      name: 'points',
      required: false,
      description: 'Array of additional [x, y] insertion points',
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'scale',
      required: false,
      defaultValue: 1.0,
      description: 'Uniform scale factor',
    ),
    InputDecl(
      kind: InputKind.angle,
      name: 'rotation',
      required: false,
      defaultValue: 0.0,
      description: 'Rotation in degrees',
    ),
  ],
);

class EditInsertCommand extends Command {
  const EditInsertCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final requested = (run.value<String>('name') ?? '').trim();
    if (requested.isEmpty) {
      return const CommandResult.failed('INSERT needs a block name.');
    }
    final block = insertableBlock(context.document, requested);
    if (block == null) {
      return CommandResult.failed(
        'There is no insertable block named "$requested".',
      );
    }
    final scale = run.value<double>('scale') ?? 1;
    if (scale.abs() < 1e-12) {
      return const CommandResult.failed('Insert scale cannot be zero.');
    }
    final rotation = (run.value<double>('rotation') ?? 0) * math.pi / 180;
    final points =
        run.extra<List<Vec2>>('insertPoints') ??
        [?run.value<Vec2>('at'), ...?run.value<List<Vec2>>('points')];
    if (points.isEmpty) return const CommandResult.cancelled();

    final layer = EntityProps(layer: context.document.currentLayer);
    // Place with the definition defaults, then open the attribute editor for
    // a single reference. This is the same order the insert button uses.
    final attributes = attributeDefaults(context.document, block.name);
    for (final def in context.document.attdefsOf(block.name)) {
      final provided = context.args[def.tag];
      if (provided != null) attributes[def.tag] = '$provided';
    }
    attributes.addAll(run.extra<Map<String, String>>('attributes') ?? const {});
    final created = [
      for (final at in points)
        InsertEntity(
          id: 0,
          props: layer,
          blockName: block.name,
          position: at,
          scale: Vec2(scale, scale),
          rotation: rotation,
          attributes: attributes,
        ),
    ];
    final committed = context.edit('Insert', (transaction) {
      transaction.addAll(created);
    });
    if (committed == null) {
      return const CommandResult.failed('Nothing was inserted.');
    }
    context.selection.replace(committed.change.added);
    final added = committed.change.added;
    if (context.isInteractive &&
        added.length == 1 &&
        context.document
            .attdefsOf(block.name)
            .any((definition) => definition.asksOnInsert)) {
      // The editor refuses to open while the command still counts as running,
      // so the request lands after this run has reported its result.
      Future<void>.delayed(Duration.zero, () {
        context.ui.requestAttributeEdit(added.single);
      });
    }
    return CommandResult(
      status: CommandStatus.ok,
      message:
          'Insert "${block.name}": ${committed.change.added.length} reference(s).',
      data: {'block': block.name, 'ids': committed.change.added},
      transaction: committed,
    );
  }
}
