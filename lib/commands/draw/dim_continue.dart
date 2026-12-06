import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'helpers.dart';

const _category = 'Draw';

const _spec = CommandSpec(
  id: 'draw.dimContinue',
  title: 'Continue Dimension',
  category: _category,
  description:
      'Places the next linear or aligned dimension from the previous '
      'second origin, on the same dimension line. Chain several next '
      'points to walk a row of features.',
  aliases: ['dco', 'dimcontinue'],
  inputs: [
    InputDecl(
      kind: InputKind.entity,
      name: 'base',
      interactive: true,
      required: false,
      description: 'Linear or aligned dimension to continue',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'next',
      interactive: true,
      required: false,
      description: 'Next extension-line origin',
    ),
    InputDecl(
      kind: InputKind.points,
      name: 'points',
      interactive: true,
      allowsEmpty: true,
      required: false,
      description: 'Array of next [x, y] origins to chain',
    ),
  ],
);

const _baselineSpec = CommandSpec(
  id: 'draw.dimBaseline',
  title: 'Baseline Dimension',
  category: _category,
  description:
      'Places the next linear or aligned dimension from the same first '
      'origin, on a dimension line stepped outward. Chain several next '
      'points to stack overall lengths.',
  aliases: ['dba', 'dimbaseline'],
  inputs: [
    InputDecl(
      kind: InputKind.entity,
      name: 'base',
      interactive: true,
      required: false,
      description: 'Linear or aligned dimension to stack from',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'next',
      interactive: true,
      required: false,
      description: 'Next extension-line origin',
    ),
    InputDecl(
      kind: InputKind.points,
      name: 'points',
      interactive: true,
      allowsEmpty: true,
      required: false,
      description: 'Array of next [x, y] origins to chain',
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'spacing',
      required: false,
      defaultValue: 8.0,
      description: 'Offset between successive dimension lines',
    ),
  ],
);

class DrawDimContinueCommand extends Command {
  const DrawDimContinueCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  String? get icon => 'dimension';

  @override
  Future<CommandResult> execute(DocumentSession session, CommandParams run) =>
      _execute(run, session, spacing: 0, label: 'Continue Dimension');

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) {
    if (current.name != 'next') return null;
    final baseId = partial.value<int>('base');
    final base = baseId == null
        ? null
        : continuableDimension(document.entity(baseId));
    if (base == null) return null;
    return (cursor) => dimContinueOverlay(base, cursor);
  }
}

class DrawDimBaselineCommand extends Command {
  const DrawDimBaselineCommand();

  @override
  CommandSpec get spec => _baselineSpec;

  @override
  String? get icon => 'dimension';

  @override
  Future<CommandResult> execute(DocumentSession session, CommandParams run) {
    final spacing = run.value<double>('spacing') ?? 8;
    if (spacing <= 1e-9) {
      return Future.value(
        const CommandResult.failed(
          'Baseline spacing must be greater than zero.',
        ),
      );
    }
    return _execute(
      run,
      session,
      spacing: spacing,
      label: 'Baseline Dimension',
    );
  }

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) {
    if (current.name != 'next') return null;
    final baseId = partial.value<int>('base');
    final base = baseId == null
        ? null
        : continuableDimension(document.entity(baseId));
    if (base == null) return null;
    final spacing = partial.value<double>('spacing') ?? 8;
    if (spacing <= 1e-9) return null;
    return (cursor) => dimBaselineOverlay(base, cursor, spacing);
  }
}

Future<CommandResult> _execute(
  CommandParams run,
  DocumentSession session, {
  required double spacing,
  required String label,
}) {
  final baseId = run.value<int>('base');
  final base = baseId == null
      ? null
      : continuableDimension(session.document.entity(baseId));
  if (base == null) {
    return Future.value(
      const CommandResult.failed(
        'DIMCONTINUE needs a linear or aligned dimension.',
      ),
    );
  }
  final origins = _suppliedOrigins(run);
  if (origins.isEmpty) return Future.value(const CommandResult.cancelled());
  final layer = EntityProps(layer: session.document.currentLayer);
  final created = <CadEntity>[];
  var current = base;
  for (final origin in origins) {
    final next = spacing > 0
        ? DimensionOperations.baselineDimension(
            current,
            origin,
            props: layer,
            spacing: spacing,
          )
        : DimensionOperations.continueDimension(current, origin, props: layer);
    if (next == null) {
      if (created.isEmpty) {
        return Future.value(
          CommandResult.failed(
            spacing > 0
                ? 'The next origin does not stack on that dimension.'
                : 'The next origin does not continue that dimension.',
          ),
        );
      }
      break;
    }
    created.add(next);
    current = next;
  }
  return Future.value(commitDraw(session, run, label, created));
}

List<Vec2> _suppliedOrigins(CommandParams run) => [
  ...?run.value<List<Vec2>>('points'),
  ?run.value<Vec2>('next'),
];

DimensionEntity? continuableDimension(CadEntity? entity) {
  if (entity is! DimensionEntity) return null;
  final type = entity.dimensionType & 0x0F;
  if (type > 1 || entity.definitionPoints.length < 2) return null;
  return entity;
}

List<OverlayShape> dimContinueOverlay(DimensionEntity base, Vec2 cursor) {
  final next = DimensionOperations.continueDimension(base, cursor);
  return _dimensionOverlay(base, next);
}

List<OverlayShape> dimBaselineOverlay(
  DimensionEntity base,
  Vec2 cursor,
  double spacing,
) {
  final next = DimensionOperations.baselineDimension(
    base,
    cursor,
    spacing: spacing,
  );
  return _dimensionOverlay(base, next);
}

List<OverlayShape> _dimensionOverlay(
  DimensionEntity base,
  DimensionEntity? next,
) {
  if (next == null || next.definitionPoints.length < 2) return const [];
  final first = next.definitionPoints[0];
  final second = next.definitionPoints[1];
  final dimLine = next.definitionPoints.length > 2
      ? next.definitionPoints[2]
      : next.textPosition;
  return (base.dimensionType & 0x0F) == 1
      ? dimAlignedOverlay(first, second, dimLine)
      : dimLinearOverlay(first, second, dimLine);
}
