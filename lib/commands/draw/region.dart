import 'dart:typed_data';

import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'hatch.dart';
import 'helpers.dart';

const _category = 'Draw';

const _spec = CommandSpec(
  id: 'draw.region',
  title: 'Region',
  category: _category,
  description:
      'Creates a 2D region from an internal point or selected closed '
      'boundaries.',
  aliases: ['reg', 'region'],
  inputs: [
    InputDecl(
      kind: InputKind.point,
      name: 'inside',
      required: false,
      description: 'A point inside the area',
    ),
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      required: false,
      description: 'Closed boundaries to convert, or the curves to search',
    ),
  ],
);

class DrawRegionCommand extends Command {
  const DrawRegionCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final inside = run.value<Vec2>('inside');
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (inside == null && ids.isEmpty) return const CommandResult.cancelled();
    final geometry = _regionGeometry(context, inside: inside, ids: ids);
    if (geometry == null) return const CommandResult.cancelled();
    if (geometry.components.isEmpty) {
      return const CommandResult.failed(
        'None of the selected objects form a closed boundary.',
      );
    }
    return commitDraw(context, 'Region', [
      RegionEntity(
        id: 0,
        props: EntityProps(layer: context.document.currentLayer),
        components: geometry.components,
        approximated: geometry.approximated,
      ),
    ]);
  }
}

RegionGeometry? _regionGeometry(
  CommandContext context, {
  required Vec2? inside,
  required List<int> ids,
}) {
  if (inside != null) {
    final loops = EditOperations.boundaryFromPick(
      _candidates(context, ids),
      inside,
    );
    return RegionGeometry.fromLoops(_toRegionLoops(loops), approximated: true);
  }
  if (ids.isNotEmpty) {
    final selected = _candidates(context, ids).toList();
    final exact = const RegionBuilder().build(selected);
    if (exact != null && exact.components.isNotEmpty) return exact;
    return RegionGeometry.fromLoops(
      _toRegionLoops(hatchLoopsFromClosed(context, ids)),
      approximated: true,
    );
  }
  return null;
}

Iterable<CadEntity> _candidates(CommandContext context, List<int> ids) {
  if (ids.isNotEmpty) {
    return [
      for (final id in ids)
        if (context.document.entity(id) != null) context.document.entity(id)!,
    ];
  }
  return context.document.activeEntities;
}

List<RegionLoop> _toRegionLoops(List<HatchLoop> loops) => [
  for (final loop in loops)
    RegionLoop([RegionPolyline(Float64List.fromList(loop.vertices))]),
];
