import 'dart:math' as math;

import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import '../preview.dart';
import 'helpers.dart';

const _category = 'Draw';

const _spec = CommandSpec(
  id: 'draw.dimAngular',
  title: 'Angular Dimension',
  category: _category,
  description:
      'Places an angular dimension. Pick an arc and its centre is the '
      'vertex; pick two lines and their intersection is the vertex; the '
      'last pick sits on the dimension arc and chooses which sector is '
      'labelled. Three points still work when a vertex is supplied.',
  aliases: ['dimangular', 'dimang'],
  inputs: [
    InputDecl(
      kind: InputKind.entity,
      name: 'arc',
      interactive: true,
      required: false,
      description: 'Arc whose sweep is dimensioned',
    ),
    InputDecl(
      kind: InputKind.entity,
      name: 'firstLine',
      interactive: true,
      required: false,
      description: 'First line of the angle',
    ),
    InputDecl(
      kind: InputKind.entity,
      name: 'secondLine',
      interactive: true,
      required: false,
      description: 'Second line of the angle',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'vertex',
      interactive: true,
      required: false,
      description: 'Vertex of the angle',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'first',
      interactive: true,
      required: false,
      description: 'A point on the first ray',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'second',
      interactive: true,
      required: false,
      description: 'A point on the second ray',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'dimLine',
      description: 'A point on the dimension arc',
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'style',
      required: false,
      description: 'Dimension style. Defaults to the current DIMSTYLE.',
    ),
  ],
);

class DrawDimAngularCommand extends Command {
  const DrawDimAngularCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  String? get icon => 'dimension';

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final styleName = dimStyleNameOfRun(run, session);
    final layer = EntityProps(layer: session.document.currentLayer);
    final arcId = run.value<int>('arc');
    if (arcId != null) {
      final target = session.document.entity(arcId);
      if (target is! ArcEntity) {
        return const CommandResult.failed(
          'Angular dimension from one object needs an arc.',
        );
      }
      final entity = DimensionOperations.angularDimensionFromArc(
        target,
        run.value<Vec2>('dimLine')!,
        props: layer,
        styleName: styleName,
      );
      if (entity == null) {
        return const CommandResult.failed(
          'The arc does not form an angle that can be labelled.',
        );
      }
      return commitDraw(session, run, 'Angular Dimension', [entity]);
    }

    final firstLineId = run.value<int>('firstLine');
    final secondLineId = run.value<int>('secondLine');
    if (firstLineId != null && secondLineId != null) {
      final first = session.document.entity(firstLineId);
      final second = session.document.entity(secondLineId);
      if (first is! LineEntity || second is! LineEntity) {
        return const CommandResult.failed(
          'Angular dimension from two objects needs two lines.',
        );
      }
      if (firstLineId == secondLineId) {
        return const CommandResult.failed('Select two different lines.');
      }
      final vertex = Intersect.lineLine(
        first.start,
        first.end,
        second.start,
        second.end,
      );
      if (vertex == null) {
        return const CommandResult.failed('The two lines are parallel.');
      }
      final entity = DimensionOperations.angularDimensionFromLines(
        first,
        second,
        run.value<Vec2>('dimLine')!,
        props: layer,
        styleName: styleName,
      );
      if (entity == null) {
        return const CommandResult.failed(
          'The two lines do not form an angle at that location.',
        );
      }
      return commitDraw(session, run, 'Angular Dimension', [entity]);
    }

    final vertex = run.value<Vec2>('vertex');
    final first = run.value<Vec2>('first');
    final second = run.value<Vec2>('second');
    if (vertex == null || first == null || second == null) {
      return const CommandResult.failed(
        'Angular dimension needs an arc, two lines, or three points.',
      );
    }
    final entity = DimensionOperations.angularDimension(
      vertex,
      first,
      second,
      run.value<Vec2>('dimLine')!,
      props: layer,
      styleName: styleName,
    );
    if (entity == null) {
      return const CommandResult.failed(
        'The three points do not form an angle.',
      );
    }
    return commitDraw(session, run, 'Angular Dimension', [entity]);
  }

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) {
    if (current.name != 'dimLine') return null;
    final requestedStyle = (partial.value<String>('style') ?? '').trim();
    final styleName = requestedStyle.isEmpty
        ? document.currentDimStyle
        : requestedStyle;
    final style = document.namedDimStyle(styleName);
    if (style == null) return null;

    final arcId = partial.value<int>('arc');
    final arc = arcId == null ? null : document.entity(arcId);
    if (arc is ArcEntity) {
      return (cursor) {
        final entity = DimensionOperations.angularDimensionFromArc(
          arc,
          cursor,
          styleName: style.name,
        );
        return entity == null ? const [] : previewOutline(document, entity);
      };
    }

    final firstLineId = partial.value<int>('firstLine');
    final secondLineId = partial.value<int>('secondLine');
    if (firstLineId != null && secondLineId != null) {
      final first = document.entity(firstLineId);
      final second = document.entity(secondLineId);
      if (first is LineEntity && second is LineEntity) {
        return (cursor) {
          final entity = DimensionOperations.angularDimensionFromLines(
            first,
            second,
            cursor,
            styleName: style.name,
          );
          return entity == null ? const [] : previewOutline(document, entity);
        };
      }
    }

    final vertex = partial.value<Vec2>('vertex');
    final first = partial.value<Vec2>('first');
    final second = partial.value<Vec2>('second');
    if (vertex == null || first == null || second == null) return null;
    return (cursor) {
      final entity = DimensionOperations.angularDimension(
        vertex,
        first,
        second,
        cursor,
        styleName: style.name,
      );
      return entity == null ? const [] : previewOutline(document, entity);
    };
  }
}

List<OverlayShape> dimAngularOverlay(
  Vec2 vertex,
  Vec2 first,
  Vec2 second,
  Vec2 cursor,
) {
  final dim = DimensionOperations.angularDimension(
    vertex,
    first,
    second,
    cursor,
  );
  if (dim == null) {
    return [OverlayLine(vertex, first), OverlayLine(vertex, second)];
  }
  final start = (dim.definitionPoints[1] - vertex).angle;
  final sweep = dim.measurement * math.pi / 180;
  final radius = vertex.distanceTo(cursor);
  return [
    OverlayLine(vertex, first),
    OverlayLine(vertex, second),
    if (radius > 1e-9)
      OverlayArc(
        center: vertex,
        radius: radius,
        startAngle: start,
        sweep: sweep,
      ),
  ];
}

List<OverlayShape> dimAngularFromLinesOverlay(
  LineEntity first,
  LineEntity second,
  Vec2 cursor,
) {
  final dim = DimensionOperations.angularDimensionFromLines(
    first,
    second,
    cursor,
  );
  if (dim == null) return const [];
  final vertex = dim.definitionPoints[0];
  final start = (dim.definitionPoints[1] - vertex).angle;
  final sweep = dim.measurement * math.pi / 180;
  final radius = vertex.distanceTo(cursor);
  return [
    if (radius > 1e-9)
      OverlayArc(
        center: vertex,
        radius: radius,
        startAngle: start,
        sweep: sweep,
      ),
  ];
}
