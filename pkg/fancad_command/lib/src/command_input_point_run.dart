part of 'command_input.dart';

/// Waits for a run of points, finished by an empty Enter.
///
/// This is the continuous-point shape used by LINE, PLINE and COPY, so a
/// command can ask for the whole run instead of writing its own point loop.
class PointRunInputSpec extends InputSpec<List<Vec2>> {
  const PointRunInputSpec({
    super.name,
    super.prompt,
    super.description,
    super.required,
    super.emptyPolicy = InputEmptyPolicy.finish,
    super.presentation,
    super.validator,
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
  String get wireName => 'points';

  @override
  InputValidation<List<Vec2>> unwrap(InputValue value) {
    if (value is! PointsValue) {
      return InputValidation.reject('Expected a list of points');
    }
    final points = value.points;
    if (points.length < minPoints) {
      return InputValidation.reject('Expected at least $minPoints point(s)');
    }
    final max = maxPoints;
    if (max != null && points.length > max) {
      return InputValidation.reject('Expected at most $max point(s)');
    }
    return InputValidation.accept(points);
  }

  @override
  InputValue? parseText(String raw) {
    if (raw.trim().isEmpty) return null;
    final points = CommandArgs.parsePoints(raw);
    return points.isEmpty ? null : InputValue.points(points);
  }

  @override
  bool accepts(InputSpec<Object?> declared) =>
      declared is PointInputSpec || super.accepts(declared);

  @override
  InputValue encode(List<Vec2> value) => InputValue.points(value);

  @override
  InputValue? normalize(Object? raw) {
    if (raw is InputValue || raw is String) return super.normalize(raw);
    final points = CommandArgs.parsePoints(raw);
    return points.isEmpty ? null : InputValue.points(points);
  }

  @override
  Map<String, Object?> get _schemaFields => _tagSchema(
    'points',
    required: ['points'],
    fields: {
      'points': {
        'type': 'array',
        'minItems': 2,
        'items': {
          'type': 'array',
          'items': {'type': 'number'},
          'minItems': 2,
          'maxItems': 2,
        },
        'description': '$_schemaDescription as [[x, y], [x, y], ...]',
      },
    },
  );
}
