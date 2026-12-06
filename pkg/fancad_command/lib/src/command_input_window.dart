part of 'command_input.dart';

/// Waits for a rectangular window.
class WindowInputSpec extends InputSpec<Bounds2> {
  const WindowInputSpec({
    super.name,
    super.prompt,
    super.description,
    super.required,
    super.emptyPolicy,
    super.presentation,
    super.validator,
    super.defaultValue,
    this.preview,
  });

  /// One window prompt for [message].
  WindowInputSpec.prompt(
    String message, {
    String? name,
    PreviewBuilder? preview,
  }) : this(name: name, presentation: _prompt(message), preview: preview);

  final PreviewBuilder? preview;

  @override
  String get wireName => 'window';

  @override
  InputValidation<Bounds2> unwrap(InputValue value) {
    if (value is! PointsValue || value.points.length != 2) {
      return InputValidation.reject('Expected two corners');
    }
    return InputValidation.accept(
      Bounds2.fromCorners(value.points.first, value.points.last),
    );
  }

  @override
  InputValue? parseText(String raw) {
    final points = CommandArgs.parsePoints(raw);
    return points.length == 2 ? InputValue.points(points) : null;
  }

  @override
  bool accepts(InputSpec<Object?> declared) =>
      declared is PointInputSpec || super.accepts(declared);

  @override
  InputValue encode(Bounds2 value) => InputValue.points([
    Vec2(value.minX, value.minY),
    Vec2(value.maxX, value.maxY),
  ]);

  @override
  InputValue? normalize(Object? raw) {
    if (raw is InputValue || raw is String) return super.normalize(raw);
    final points = CommandArgs.parsePoints(raw);
    return points.length == 2 ? InputValue.points(points) : null;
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
