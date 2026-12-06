import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _category = 'Modify';

const _inputs = [
  InputDecl(
    kind: InputKind.selection,
    name: 'ids',
    description: 'Entities to operate on',
  ),
  InputDecl(
    kind: InputKind.confirm,
    name: 'keepSources',
    required: false,
    defaultValue: false,
    description: 'Keep the input regions instead of deleting them',
  ),
];

const _spec = CommandSpec(
  id: 'edit.union',
  title: 'Union',
  category: _category,
  description: 'Combines REGION objects into one region.',
  aliases: ['union', 'uni'],
  inputs: _inputs,
);

const _subtractSpec = CommandSpec(
  id: 'edit.subtract',
  title: 'Subtract',
  category: _category,
  description:
      'Removes the later REGION objects from the first one, leaving the '
      'remaining area.',
  aliases: ['subtract', 'sub'],
  inputs: _inputs,
);

const _intersectSpec = CommandSpec(
  id: 'edit.intersect',
  title: 'Intersect',
  category: _category,
  description: 'Keeps only the area shared by every selected REGION object.',
  aliases: ['intersect', 'inter'],
  inputs: _inputs,
);

abstract class _RegionBooleanCommand extends Command {
  const _RegionBooleanCommand();

  String get label;
  RegionOp get operation;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.length < 2) {
      return CommandResult.failed('$label needs at least two REGION objects.');
    }
    final regions = <RegionEntity>[];
    for (final id in ids) {
      final entity = context.document.entity(id);
      if (entity is RegionEntity) {
        regions.add(entity);
      } else {
        return CommandResult.failed(
          '$label only accepts REGION objects; '
          '${entity?.kind.name ?? 'id $id'} is not a REGION.',
        );
      }
    }
    final result = const ClipperRegionBoolean().apply(operation, [
      for (final region in regions) region.geometry,
    ]);
    if (result.components.isEmpty) {
      return CommandResult.failed('$label produced an empty region.');
    }
    final keep = run.value<bool>('keepSources') ?? false;
    final first = regions.first;
    final committed = context.edit(label, (transaction) {
      if (!keep) transaction.eraseAll(ids);
      transaction.add(
        RegionEntity(
          id: 0,
          props: first.props,
          components: result.components,
          approximated: true,
        ),
      );
    });
    if (committed == null) {
      return const CommandResult.failed(
        'The REGION operation changed nothing.',
      );
    }
    if (committed.change.added.isNotEmpty) {
      context.selection.replace(committed.change.added);
    } else {
      context.selection.clear();
    }
    return CommandResult(
      status: CommandStatus.ok,
      message: '$label: ${committed.change.added.length} object(s) created.',
      data: {'ids': committed.change.added},
      transaction: committed,
    );
  }
}

class RegionUnionCommand extends _RegionBooleanCommand {
  const RegionUnionCommand();

  @override
  CommandSpec get spec => _spec;
  @override
  RegionOp get operation => RegionOp.union;
  @override
  String get label => 'Union';
}

class RegionSubtractCommand extends _RegionBooleanCommand {
  const RegionSubtractCommand();

  @override
  CommandSpec get spec => _subtractSpec;
  @override
  RegionOp get operation => RegionOp.subtract;
  @override
  String get label => 'Subtract';
}

class RegionIntersectCommand extends _RegionBooleanCommand {
  const RegionIntersectCommand();

  @override
  CommandSpec get spec => _intersectSpec;
  @override
  RegionOp get operation => RegionOp.intersect;
  @override
  String get label => 'Intersect';
}
