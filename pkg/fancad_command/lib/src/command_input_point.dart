part of 'command_input.dart';

/// Waits for a point, picked with the crosshair or typed.
class PointInputSpec extends InputSpec<Vec2> {
  const PointInputSpec({
    super.name,
    super.prompt,
    super.description,
    super.required,
    super.emptyPolicy,
    super.validator,
    super.defaultValue,
    this.basePoint,
    this.preview,
    this.markers = const [],
  });

  /// One point prompt for [message].
  PointInputSpec.prompt(
    String message, {
    String? name,
    Vec2? basePoint,
    PreviewBuilder? preview,
    List<Vec2> markers = const [],
    InputEmptyPolicy emptyPolicy = InputEmptyPolicy.invalid,
  }) : this(
         name: name,
         prompt: message,
         basePoint: basePoint,
         preview: preview,
         markers: markers,
         emptyPolicy: emptyPolicy,
       );

  final Vec2? basePoint;
  final PreviewBuilder? preview;
  final List<Vec2> markers;

  @override
  String get wireName => 'point';

  @override
  CommandPromptKind get kind => CommandPromptKind.point;

  @override
  InputValidation<Vec2> unwrap(InputValue value) => switch (value) {
    PointValue(:final x, :final y) => InputValidation.accept(Vec2(x, y)),
    _ => InputValidation.reject('Expected a point'),
  };

  @override
  InputValue? parseText(String raw) {
    final point = CommandArgs.parsePoint(raw);
    return point == null ? null : InputValue.point(point.x, point.y);
  }

  @override
  InputValue encode(Vec2 value) => InputValue.point(value.x, value.y);

  @override
  Map<String, Object?> get _schemaFields => _tagSchema(
    'point',
    required: ['x', 'y'],
    fields: {
      'x': {'type': 'number'},
      'y': {'type': 'number'},
    },
  );
}
