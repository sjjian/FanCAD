import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import '../preview.dart';
import 'helpers.dart';

const _category = 'Draw';

const _dimInputs = [
  InputDecl(
    kind: InputKind.entity,
    name: 'target',
    interactive: true,
    required: false,
    description: 'Line whose endpoints become the two origins',
  ),
  InputDecl(
    kind: InputKind.point,
    name: 'first',
    interactive: true,
    required: false,
    description: 'First extension-line origin',
  ),
  InputDecl(
    kind: InputKind.point,
    name: 'second',
    interactive: true,
    required: false,
    description: 'Second extension-line origin',
  ),
  InputDecl(
    kind: InputKind.point,
    name: 'dimLine',
    description: 'A point on the dimension line',
  ),
  InputDecl(
    kind: InputKind.text,
    name: 'style',
    required: false,
    description: 'Dimension style. Defaults to the current DIMSTYLE.',
  ),
];

const _spec = CommandSpec(
  id: 'draw.dimLinear',
  title: 'Linear Dimension',
  category: _category,
  description:
      'Places a horizontal or vertical dimension. The dimension-line pick '
      'chooses the axis: above or below the origins measures width; left '
      'or right measures height. A line can stand in for the two origins.',
  aliases: ['dli', 'dimlinear', 'dim'],
  inputs: _dimInputs,
);

const _alignedSpec = CommandSpec(
  id: 'draw.dimAligned',
  title: 'Aligned Dimension',
  category: _category,
  description:
      'Places a dimension parallel to the two origins. The text is the '
      'true distance, not the horizontal or vertical component. A line '
      'can stand in for the two origins.',
  aliases: ['dal', 'dimaligned'],
  inputs: _dimInputs,
);

class DrawDimLinearCommand extends Command {
  const DrawDimLinearCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  String? get icon => 'dimension';

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final origins = _dimOrigins(run, session, command: 'DIMLINEAR');
    if (origins.error != null) {
      return CommandResult.failed(origins.error!);
    }
    final entity = DimensionOperations.linearDimension(
      origins.first,
      origins.second,
      run.value<Vec2>('dimLine')!,
      props: EntityProps(layer: session.document.currentLayer),
      styleName: dimStyleNameOfRun(run, session),
      sourceIds: origins.sourceIds,
    );
    if (entity == null) {
      return const CommandResult.failed(
        'The measurement is zero. Place the dimension line so it shows a '
        'horizontal or vertical length.',
      );
    }
    return commitDraw(session, run, 'Linear Dimension', [entity]);
  }

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) => _linearPreview(document, partial, current, aligned: false);
}

class DrawDimAlignedCommand extends Command {
  const DrawDimAlignedCommand();

  @override
  CommandSpec get spec => _alignedSpec;

  @override
  String? get icon => 'dimension';

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final origins = _dimOrigins(run, session, command: 'DIMALIGNED');
    if (origins.error != null) {
      return CommandResult.failed(origins.error!);
    }
    final entity = DimensionOperations.alignedDimension(
      origins.first,
      origins.second,
      run.value<Vec2>('dimLine')!,
      props: EntityProps(layer: session.document.currentLayer),
      styleName: dimStyleNameOfRun(run, session),
      sourceIds: origins.sourceIds,
    );
    if (entity == null) {
      return const CommandResult.failed('The two origins are the same point.');
    }
    return commitDraw(session, run, 'Aligned Dimension', [entity]);
  }

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) => _linearPreview(document, partial, current, aligned: true);
}

/// The dimension the cursor would place, drawn with the same operation the
/// command executes.
PreviewBuilder? _linearPreview(
  CadDocument document,
  CommandParams partial,
  InputDecl current, {
  required bool aligned,
}) {
  if (current.name != 'dimLine') return null;
  final targetId = partial.value<int>('target');
  final target = targetId == null ? null : document.entity(targetId);
  final first = target is LineEntity
      ? target.start
      : partial.value<Vec2>('first');
  final second = target is LineEntity
      ? target.end
      : partial.value<Vec2>('second');
  if (first == null || second == null) return null;
  final requestedStyle = (partial.value<String>('style') ?? '').trim();
  final styleName = requestedStyle.isEmpty
      ? document.currentDimStyle
      : requestedStyle;
  final style = document.namedDimStyle(styleName);
  if (style == null) return null;
  final sourceIds = target is LineEntity ? [target.id] : const <int>[];
  return (cursor) {
    final entity = aligned
        ? DimensionOperations.alignedDimension(
            first,
            second,
            cursor,
            styleName: style.name,
            sourceIds: sourceIds,
          )
        : DimensionOperations.linearDimension(
            first,
            second,
            cursor,
            styleName: style.name,
            sourceIds: sourceIds,
          );
    return entity == null ? const [] : previewOutline(document, entity);
  };
}

/// Two extension-line origins: a line's endpoints, or two picked points.
({Vec2 first, Vec2 second, List<int> sourceIds, String? error}) _dimOrigins(
  CommandParams run,
  DocumentSession session, {
  required String command,
}) {
  final targetId = run.value<int>('target');
  if (targetId != null) {
    final target = session.document.entity(targetId);
    if (target is! LineEntity) {
      return (
        first: const Vec2.zero(),
        second: const Vec2.zero(),
        sourceIds: const <int>[],
        error: '$command from an object needs a line.',
      );
    }
    return (
      first: target.start,
      second: target.end,
      sourceIds: [target.id],
      error: null,
    );
  }
  final first = run.value<Vec2>('first');
  final second = run.value<Vec2>('second');
  if (first == null || second == null) {
    return (
      first: const Vec2.zero(),
      second: const Vec2.zero(),
      sourceIds: const <int>[],
      error: '$command needs two origins.',
    );
  }
  return (first: first, second: second, sourceIds: const <int>[], error: null);
}
