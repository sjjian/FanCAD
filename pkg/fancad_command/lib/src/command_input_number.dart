part of 'command_input.dart';

/// Waits for a real number.
class NumberInputSpec extends InputSpec<double> {
  const NumberInputSpec({
    super.name,
    super.prompt,
    super.description,
    super.required,
    super.emptyPolicy,
    super.presentation,
    super.validator,
    super.defaultValue,
    this.min,
    this.max,
  });

  /// One number prompt for [message], with the usual default handling.
  NumberInputSpec.prompt(
    String message, {
    String? name,
    double? defaultValue,
    num? min,
    num? max,
  }) : this(
         name: name,
         presentation: _prompt(message, defaultLabel: defaultValue?.toString()),
         defaultValue: defaultValue,
         emptyPolicy: defaultValue == null
             ? InputEmptyPolicy.invalid
             : InputEmptyPolicy.acceptDefault,
         min: min,
         max: max,
       );

  @override
  String get wireName => 'number';

  @override
  final num? min;

  @override
  final num? max;

  @override
  InputValidation<double> unwrap(InputValue value) {
    if (value is! NumberValue) {
      return InputValidation.reject('Expected a number');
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
      declared is NumberInputSpec ||
      declared is DistanceInputSpec ||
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

InputValidation<T> _checkRange<T extends num>(T value, num? min, num? max) {
  if (min != null && value < min) {
    return InputValidation.reject('Must be at least $min');
  }
  if (max != null && value > max) {
    return InputValidation.reject('Must be at most $max');
  }
  return InputValidation.accept(value);
}
