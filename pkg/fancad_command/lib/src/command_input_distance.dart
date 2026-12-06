part of 'command_input.dart';

/// Waits for a length, entered as a number or picked as two points.
class DistanceInputSpec extends InputSpec<double> {
  const DistanceInputSpec({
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

  /// One length prompt for [message].
  DistanceInputSpec.prompt(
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
  String get wireName => 'distance';

  @override
  CommandPromptKind get kind => CommandPromptKind.measure;

  @override
  final num? min;

  @override
  final num? max;

  @override
  InputValidation<double> unwrap(InputValue value) {
    if (value is! NumberValue) {
      return InputValidation.reject('Expected a distance');
    }
    return _checkRange(value.value.toDouble(), min, max);
  }

  @override
  InputValue? parseText(String raw) {
    final parsed = double.tryParse(raw.trim());
    return parsed == null ? null : InputValue.number(parsed);
  }

  @override
  bool accepts(InputSpec<Object?> declared) =>
      declared is DistanceInputSpec ||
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
        if (min != null) 'minimum': min,
        if (max != null) 'maximum': max,
      },
    },
  );
}
