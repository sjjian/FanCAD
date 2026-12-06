import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'describe.dart';

const _category = 'Inquiry';

const _spec = CommandSpec(
  id: 'query.entities',
  title: 'Query Entities',
  category: _category,
  description:
      'Finds entities matching optional filters and returns their ids and '
      'properties. Use layer, kind and a bounding window to narrow a large '
      'drawing to the part you care about.',
  inputs: [
    InputDecl(
      kind: InputKind.text,
      name: 'layer',
      description: 'Restrict to one layer',
      required: false,
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'kind',
      description: 'Restrict to one entity type, for example line or circle',
      required: false,
    ),
    InputDecl(
      kind: InputKind.json,
      name: 'window',
      description: 'Bounding box as [minX, minY, maxX, maxY]',
      required: false,
    ),
    InputDecl(
      kind: InputKind.integer,
      name: 'limit',
      description: 'Maximum number of results',
      required: false,
      defaultValue: 200,
    ),
  ],
);

class QueryEntitiesCommand extends Command {
  const QueryEntitiesCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  CommandRisk get risk => CommandRisk.readOnly;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final layer = run.value<String>('layer');
    final kind = run.value<String>('kind')?.toLowerCase();
    final limit = run.value<int>('limit') ?? 200;
    final windowValues = run.value<Object?>('window');
    Bounds2? window;
    if (windowValues is List && windowValues.length >= 4) {
      final numbers = [
        for (final value in windowValues) (value as num).toDouble(),
      ];
      window = Bounds2(numbers[0], numbers[1], numbers[2], numbers[3]);
    }

    // The spatial index turns a windowed query from a full scan into a tree
    // descent, which is the difference between a usable AI tool and a timeout
    // on a large drawing.
    final candidates = window == null
        ? context.document.activeEntities
        : [
            for (final id in context.document.queryVisible(window))
              ?context.document.entity(id),
          ];

    final matches = <Map<String, Object?>>[];
    var total = 0;
    for (final entity in candidates) {
      if (layer != null && entity.props.layer != layer) continue;
      if (kind != null && entity.kind.name.toLowerCase() != kind) continue;
      total++;
      if (matches.length < limit) {
        matches.add(describeEntity(context.document, entity));
      }
    }
    return CommandResult(
      status: CommandStatus.ok,
      message: total <= limit
          ? '$total object(s) matched.'
          : '$total object(s) matched; the first $limit are returned.',
      data: {'total': total, 'returned': matches.length, 'entities': matches},
    );
  }
}
