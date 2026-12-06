import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import '../preview.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.fillet',
  title: 'Fillet',
  category: _category,
  description:
      'Rounds the corner between two lines, vertices of a polyline, or a '
      'region corner with an arc of a given radius. Pass all=true to fillet '
      'every straight corner of a polyline or region. A radius of zero trims '
      'or extends two lines to a sharp corner.',
  aliases: ['f', 'fillet'],
  inputs: [
    InputDecl(
      kind: InputKind.distance,
      name: 'radius',
      required: false,
      description: 'Fillet radius; 0 for a sharp corner',
    ),
    InputDecl(
      kind: InputKind.confirm,
      name: 'all',
      required: false,
      description: 'Round every straight vertex of a polyline',
    ),
    InputDecl(
      kind: InputKind.entity,
      name: 'first',
      interactive: true,
      required: false,
      description: 'First line',
    ),
    InputDecl(
      kind: InputKind.entity,
      name: 'second',
      interactive: true,
      required: false,
      description: 'Second line',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'pick1',
      interactive: true,
      required: false,
      description: 'Point on the first line that marks the side to keep',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'pick2',
      required: false,
      description: 'Point on the second line that marks the side to keep',
    ),
  ],
);

class EditFilletCommand extends Command {
  const EditFilletCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  String? get icon => 'fillet';

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final radius = run.value<double>('radius') ?? 0;
    if (radius < 0) {
      return const CommandResult.failed('The radius cannot be negative.');
    }
    final all = run.value<bool>('all') ?? false;
    final firstId = run.value<int>('first');
    final secondId = run.value<int>('second');
    if (firstId == null) return const CommandResult.cancelled();
    final first = session.document.entity(firstId);
    if (first == null) return const CommandResult.cancelled();

    if (first is RegionEntity) {
      return _filletRegion(run, session, first, radius, all);
    }
    if (first is PolylineEntity && (secondId == null || secondId == firstId)) {
      return _filletPolyline(run, session, first, radius, all);
    }

    final second = secondId == null ? null : session.document.entity(secondId);
    if (first is! LineEntity || second is! LineEntity) {
      return const CommandResult.failed(
        'Fillet a polyline vertex, or two lines.',
      );
    }
    if (firstId == secondId) {
      return const CommandResult.failed('Select two different lines.');
    }

    final pick1 = run.value<Vec2>('pick1') ?? null ?? first.midpoint;
    final pick2 = run.value<Vec2>('pick2') ?? second.midpoint;
    final result = EditOperations.filletLines(
      first,
      second,
      radius,
      pick1,
      pick2,
      arcProps: EntityProps(layer: session.document.currentLayer),
    );
    if (result == null) {
      return const CommandResult.failed(
        'The two lines are parallel or do not form a filletable corner.',
      );
    }

    final committed = editCommand(session, run, 'Fillet', (transaction) {
      transaction
        ..modify(result.first)
        ..modify(result.second);
      if (result.arc != null) transaction.add(result.arc!);
    });
    if (committed == null) {
      return const CommandResult.failed(
        'Nothing was filleted; the lines may be on a locked layer.',
      );
    }
    session.selection.replace([
      result.first.id,
      result.second.id,
      ...committed.change.added,
    ]);
    return CommandResult(
      status: CommandStatus.ok,
      message: result.arc == null
          ? 'Fillet: lines meet at a sharp corner.'
          : 'Fillet: radius ${radius.toStringAsFixed(4)}.',
      data: {
        'ids': [result.first.id, result.second.id, ...committed.change.added],
      },
      transaction: committed,
    );
  }

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) {
    if (current.name != 'pick1') return null;
    final radius = partial.value<double>('radius') ?? 0;
    if (radius < 0) return null;
    final firstId = partial.value<int>('first');
    if (firstId == null) return null;
    final first = document.entity(firstId);
    if (first == null) return null;
    final secondId = partial.value<int>('second');
    if (first is PolylineEntity && (secondId == null || secondId == firstId)) {
      if (radius <= 0) return null;
      return (cursor) {
        final result = EditOperations.filletPolylineVertex(
          first,
          cursor,
          radius,
        );
        return result == null ? const [] : previewOutline(document, result);
      };
    }
    final second = secondId == null ? null : document.entity(secondId);
    if (first is! LineEntity || second is! LineEntity) return null;
    final pick2 = second.midpoint;
    return (cursor) {
      final result = EditOperations.filletLines(
        first,
        second,
        radius,
        cursor,
        pick2,
      );
      if (result == null) return const [];
      return [
        ...previewOutline(document, result.first),
        ...previewOutline(document, result.second),
        if (result.arc case final arc?) ...previewOutline(document, arc),
      ];
    };
  }
}

Future<CommandResult> _filletRegion(
  CommandParams run,
  DocumentSession session,
  RegionEntity region,
  double radius,
  bool all,
) async {
  if (radius <= 0) {
    return const CommandResult.failed(
      'A region fillet needs a positive radius.',
    );
  }
  final pick = run.value<Vec2>('pick1');
  if (!all && pick == null) {
    return const CommandResult.failed('Pick the region vertex to round.');
  }
  final result = all
      ? const RegionFillet().all(region.geometry, radius)
      : const RegionFillet().vertex(region.geometry, pick!, radius);
  if (result == null || result.components.isEmpty) {
    return CommandResult.failed(
      all
          ? 'No region corner could be filleted; the radius may be larger '
                'than the adjoining edges.'
          : 'That region corner cannot be filleted; the radius may be larger '
                'than the adjoining edges, or the corner may not be '
                'filletable.',
    );
  }
  final filleted = RegionEntity(
    id: region.id,
    props: region.props,
    components: result.components,
    approximated: result.approximated,
    valid: region.valid,
  );
  final committed = editCommand(session, run, 'Fillet', (transaction) {
    transaction.modify(filleted);
  });
  if (committed == null) {
    return const CommandResult.failed(
      'Nothing was filleted; the region may be on a locked layer.',
    );
  }
  session.selection.replace([region.id]);
  return CommandResult(
    status: CommandStatus.ok,
    message: all
        ? 'Fillet: region, radius ${radius.toStringAsFixed(4)}.'
        : 'Fillet: region corner, radius ${radius.toStringAsFixed(4)}.',
    data: {
      'ids': [region.id],
    },
    transaction: committed,
  );
}

Future<CommandResult> _filletPolyline(
  CommandParams run,
  DocumentSession session,
  PolylineEntity polyline,
  double radius,
  bool all,
) async {
  if (radius <= 0) {
    return const CommandResult.failed(
      'A polyline fillet needs a positive radius.',
    );
  }
  final pick = run.value<Vec2>('pick1');
  if (!all && pick == null) {
    return const CommandResult.failed('Pick the polyline vertex to round.');
  }
  final result = all
      ? EditOperations.filletPolyline(polyline, radius)
      : EditOperations.filletPolylineVertex(polyline, pick!, radius);
  if (result == null) {
    return CommandResult.failed(
      all
          ? 'No polyline vertex could be filleted; the radius may be '
                'larger than the adjoining segments.'
          : 'That vertex cannot be filleted; the radius may be larger than '
                'the adjoining segments, or the corner may already be an arc.',
    );
  }
  final committed = editCommand(session, run, 'Fillet', (transaction) {
    transaction.modify(result);
  });
  if (committed == null) {
    return const CommandResult.failed(
      'Nothing was filleted; the polyline may be on a locked layer.',
    );
  }
  session.selection.replace([polyline.id]);
  return CommandResult(
    status: CommandStatus.ok,
    message: all
        ? 'Fillet: polyline, radius ${radius.toStringAsFixed(4)}.'
        : 'Fillet: polyline vertex, radius ${radius.toStringAsFixed(4)}.',
    data: {
      'ids': [polyline.id],
    },
    transaction: committed,
  );
}
