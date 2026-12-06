part of 'command_input.dart';

/// Waits for a run of points, finished by an empty Enter.
///
/// This is the continuous-point shape used by LINE, PLINE and COPY, so a
/// command can ask for the whole run instead of writing its own point loop.
class PointRunInputSpec extends InputSpec<List<Vec2>> {
  const PointRunInputSpec({
    super.name,
    super.prompt,
    super.type = ParamType.points,
    super.description,
    super.required,
    super.emptyPolicy = InputEmptyPolicy.finish,
    super.presentation,
    super.validator,
    super.paramTypes = const {ParamType.point},
    super.defaultValue,
    this.basePoint,
    this.preview,
    this.markers = const [],
    this.minPoints = 1,
    this.maxPoints,
  });

  final Vec2? basePoint;
  final PreviewBuilder? preview;
  final List<Vec2> markers;
  final int minPoints;
  final int? maxPoints;

  @override
  Map<String, Object?> get _schemaFields => {
    'type': 'array',
    'minItems': 2,
    'items': {
      'type': 'array',
      'items': {'type': 'number'},
      'minItems': 2,
      'maxItems': 2,
    },
    'description': '$_schemaDescription as [[x, y], [x, y], ...]',
  };
}
