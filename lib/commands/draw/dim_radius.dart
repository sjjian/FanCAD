import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import '../preview.dart';
import 'helpers.dart';

const _category = 'Draw';

const _radiusInputs = [
  InputDecl(
    kind: InputKind.entity,
    name: 'target',
    interactive: true,
    required: false,
    description: 'Circle or arc to dimension',
  ),
  InputDecl(
    kind: InputKind.point,
    name: 'dimLine',
    description: 'Arrow tip and text location',
  ),
  InputDecl(
    kind: InputKind.text,
    name: 'style',
    required: false,
    description: 'Dimension style. Defaults to the current DIMSTYLE.',
  ),
];

const _spec = CommandSpec(
  id: 'draw.dimRadius',
  title: 'Radius Dimension',
  category: _category,
  description:
      'Places a radius dimension on a circle or arc. The second pick is '
      'the arrow tip; the text is the radius, prefixed with R.',
  aliases: ['dimradius', 'dimrad'],
  inputs: _radiusInputs,
);

const _diameterSpec = CommandSpec(
  id: 'draw.dimDiameter',
  title: 'Diameter Dimension',
  category: _category,
  description:
      'Places a diameter dimension on a circle or arc. The second pick is '
      'the arrow tip; the text is the diameter, prefixed with Ø.',
  aliases: ['dimdiameter', 'dimdia'],
  inputs: _radiusInputs,
);

class DrawDimRadiusCommand extends Command {
  const DrawDimRadiusCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  String? get icon => 'dimension';

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final target = _dimensionTarget(run, session, 'Radius');
    if (target.error != null) return CommandResult.failed(target.error!);
    final entity = DimensionOperations.radiusDimension(
      target.entity!,
      run.value<Vec2>('dimLine')!,
      props: EntityProps(layer: session.document.currentLayer),
      styleName: dimStyleNameOfRun(run, session),
    );
    if (entity == null) {
      return const CommandResult.failed(
        'The circle or arc has no radius to measure.',
      );
    }
    return commitDraw(session, run, 'Radius Dimension', [entity]);
  }

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) => _radiusPreview(document, partial, current, diameter: false);
}

class DrawDimDiameterCommand extends Command {
  const DrawDimDiameterCommand();

  @override
  CommandSpec get spec => _diameterSpec;

  @override
  String? get icon => 'dimension';

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final target = _dimensionTarget(run, session, 'Diameter');
    if (target.error != null) return CommandResult.failed(target.error!);
    final entity = DimensionOperations.diameterDimension(
      target.entity!,
      run.value<Vec2>('dimLine')!,
      props: EntityProps(layer: session.document.currentLayer),
      styleName: dimStyleNameOfRun(run, session),
    );
    if (entity == null) {
      return const CommandResult.failed(
        'The circle or arc has no diameter to measure.',
      );
    }
    return commitDraw(session, run, 'Diameter Dimension', [entity]);
  }

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) => _radiusPreview(document, partial, current, diameter: true);
}

PreviewBuilder? _radiusPreview(
  CadDocument document,
  CommandParams partial,
  InputDecl current, {
  required bool diameter,
}) {
  if (current.name != 'dimLine') return null;
  final targetId = partial.value<int>('target');
  final target = targetId == null ? null : document.entity(targetId);
  final CadEntity measured;
  if (target is CircleEntity) {
    measured = target;
  } else if (target is ArcEntity) {
    measured = target;
  } else {
    return null;
  }
  final requestedStyle = (partial.value<String>('style') ?? '').trim();
  final styleName = requestedStyle.isEmpty
      ? document.currentDimStyle
      : requestedStyle;
  final style = document.namedDimStyle(styleName);
  if (style == null) return null;
  return (cursor) {
    final entity = diameter
        ? DimensionOperations.diameterDimension(
            measured,
            cursor,
            styleName: style.name,
          )
        : DimensionOperations.radiusDimension(
            measured,
            cursor,
            styleName: style.name,
          );
    return entity == null ? const [] : previewOutline(document, entity);
  };
}

({CadEntity? entity, String? error}) _dimensionTarget(
  CommandParams run,
  DocumentSession session,
  String label,
) {
  final targetId = run.value<int>('target');
  if (targetId == null) {
    return (entity: null, error: '$label dimension needs a circle or an arc.');
  }
  final target = session.document.entity(targetId);
  if (target == null || (target is! CircleEntity && target is! ArcEntity)) {
    return (entity: null, error: '$label dimension needs a circle or an arc.');
  }
  return (entity: target, error: null);
}
