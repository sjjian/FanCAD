part of 'command_input.dart';

/// Waits for a whole number.
class IntegerInputSpec extends InputSpec<int> {
  const IntegerInputSpec({
    super.name,
    super.prompt,
    super.description,
    super.required,
    super.emptyPolicy,
    super.validator,
    super.defaultValue,
    this.min,
    this.max,
  });

  /// One integer prompt for [message], with the usual default handling.
  IntegerInputSpec.prompt(
    String message, {
    String? name,
    int? defaultValue,
    num? min,
    num? max,
  }) : this(
         name: name,
         prompt: message,
         defaultValue: defaultValue,
         emptyPolicy: defaultValue == null
             ? InputEmptyPolicy.invalid
             : InputEmptyPolicy.acceptDefault,
         min: min,
         max: max,
       );

  @override
  String get wireName => 'integer';

  @override
  CommandPromptKind get kind => CommandPromptKind.number;

  @override
  final num? min;

  @override
  final num? max;

  @override
  InputValidation<int> unwrap(InputValue value) {
    // A command that declares an EntityInputSpec often reads it through the
    // shared integer accessor; an entity id is a whole number too.
    if (value is EntityValue) return _checkRange(value.id, min, max);
    if (value is! NumberValue) {
      return InputValidation.reject('Expected a whole number');
    }
    final number = value.value;
    if (number is! int && number.roundToDouble() != number.toDouble()) {
      return InputValidation.reject('Expected a whole number');
    }
    return _checkRange(number.toInt(), min, max);
  }

  @override
  InputValue? parseText(String raw) {
    final parsed = int.tryParse(raw.trim());
    return parsed == null ? null : InputValue.number(parsed);
  }

  @override
  bool accepts(InputSpec<Object?> declared) =>
      declared is IntegerInputSpec ||
      declared is NumberInputSpec ||
      super.accepts(declared);

  @override
  InputValue encode(int value) => InputValue.number(value);

  @override
  Map<String, Object?> get _schemaFields => _tagSchema(
    'number',
    required: ['value'],
    fields: {
      'value': {
        'type': 'integer',
        if (min != null) 'minimum': min,
        if (max != null) 'maximum': max,
      },
    },
  );
}
