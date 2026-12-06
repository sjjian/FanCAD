part of 'command_input.dart';

/// Waits for an angle, entered in degrees on the command line.
///
/// The value stays in degrees on this side of the boundary. A command that
/// needs radians converts once, when it builds geometry.
class AngleInputSpec extends InputSpec<double> {
  const AngleInputSpec({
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
    this.min,
    this.max,
  });

  /// One angle prompt for [message].
  AngleInputSpec.prompt(
    String message, {
    String? name,
    Vec2? basePoint,
    PreviewBuilder? preview,
    List<Vec2> markers = const [],
  }) : this(
         name: name,
         prompt: message,
         basePoint: basePoint,
         preview: preview,
         markers: markers,
       );

  final Vec2? basePoint;
  final PreviewBuilder? preview;
  final List<Vec2> markers;

  @override
  String get wireName => 'angle';

  @override
  CommandPromptKind get kind => CommandPromptKind.measure;

  @override
  final num? min;

  @override
  final num? max;

  @override
  InputValidation<double> unwrap(InputValue value) {
    if (value is! NumberValue) {
      return InputValidation.reject('Expected an angle');
    }
    return _checkRange(value.value.toDouble(), min, max);
  }

  @override
  InputValue? parseText(String raw) {
    var text = raw.trim();
    if (text.startsWith('<')) text = text.substring(1).trim();
    final degrees = double.tryParse(text);
    return degrees == null ? null : InputValue.number(degrees);
  }

  @override
  bool accepts(InputSpec<Object?> declared) =>
      declared is AngleInputSpec ||
      declared is NumberInputSpec ||
      super.accepts(declared);

  @override
  InputValue encode(double value) => InputValue.number(value);

  @override
  Map<String, Object?> get _schemaFields => _tagSchema(
    'number',
    required: ['value'],
    fields: {
      'value': {
        'type': 'number',
        'description': 'Degrees',
        if (min != null) 'minimum': min,
        if (max != null) 'maximum': max,
      },
    },
  );
}
