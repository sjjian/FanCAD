import 'dart:typed_data';

import 'package:fancad_command/fancad_command.dart';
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
      interactive: true,
      required: false,
      description: 'A point inside the area',
    ),
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      interactive: true,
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
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final inside = run.value<Vec2>('inside');
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (inside == null && ids.isEmpty) return const CommandResult.cancelled();
    final geometry = _regionGeometry(session, inside: inside, ids: ids);
    if (geometry == null) return const CommandResult.cancelled();
    if (geometry.components.isEmpty) {
      return const CommandResult.failed(
        'None of the selected objects form a closed boundary.',
      );
    }
    return commitDraw(session, run, 'Region', [
      RegionEntity(
        id: 0,
        props: EntityProps(layer: session.document.currentLayer),
        components: geometry.components,
        approximated: geometry.approximated,
      ),
    ]);
  }

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) {
    if (current.name != 'inside') return null;
    final ids = partial.value<List<int>>('ids') ?? const <int>[];
    return (cursor) {
      final candidates = ids.isEmpty
          ? document.activeEntities
          : [for (final id in ids) ?document.entity(id)];
      return hatchLoopOutlines(
        EditOperations.boundaryFromPick(candidates, cursor),
      );
    };
  }
}

RegionGeometry? _regionGeometry(
  DocumentSession session, {
  required Vec2? inside,
  required List<int> ids,
}) {
  if (inside != null) {
    final loops = EditOperations.boundaryFromPick(
      _candidates(session, ids),
      inside,
    );
    return RegionGeometry.fromLoops(_toRegionLoops(loops), approximated: true);
  }
  if (ids.isNotEmpty) {
    final selected = _candidates(session, ids).toList();
    final exact = const RegionBuilder().build(selected);
    if (exact != null && exact.components.isNotEmpty) return exact;
    return RegionGeometry.fromLoops(
      _toRegionLoops(hatchLoopsFromClosed(session, ids)),
      approximated: true,
    );
  }
  return null;
}

Iterable<CadEntity> _candidates(DocumentSession session, List<int> ids) {
  if (ids.isNotEmpty) {
    return [
      for (final id in ids)
        if (session.document.entity(id) != null) session.document.entity(id)!,
    ];
  }
  return session.document.activeEntities;
}

List<RegionLoop> _toRegionLoops(List<HatchLoop> loops) => [
  for (final loop in loops)
    RegionLoop([RegionPolyline(Float64List.fromList(loop.vertices))]),
];
