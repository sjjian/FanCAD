part of 'command_input.dart';

/// Waits for one of [options].
class KeywordInputSpec extends InputSpec<String> {
  const KeywordInputSpec({
    String? name,
    String? prompt,
    String description = '',
    bool required = true,
    InputEmptyPolicy emptyPolicy = InputEmptyPolicy.invalid,
    InputPresentation? presentation,
    InputValidator<String>? validator,
    required this.options,
    String? defaultOption,
  }) : super(
         name: name,
         prompt: prompt,
         description: description,
         required: required,
         emptyPolicy: emptyPolicy,
         presentation: presentation,
         validator: validator,
         defaultValue: defaultOption,
       );

  /// One keyword prompt for [message] offering [options].
  KeywordInputSpec.prompt(
    String message,
    List<String> options, {
    String? name,
    String? defaultOption,
  }) : this(
         name: name,
         presentation: _prompt(
           message,
           options: options,
           defaultLabel: defaultOption,
         ),
         options: options,
         defaultOption: defaultOption,
         emptyPolicy: defaultOption == null
             ? InputEmptyPolicy.invalid
             : InputEmptyPolicy.acceptDefault,
       );

  final List<String> options;

  String? get defaultOption => defaultValue;

  @override
  String get wireName => 'choice';

  @override
  List<String> get schemaOptions => options;

  @override
  InputValidation<String> unwrap(InputValue value) {
    if (value is! TextValue) {
      return InputValidation.reject('Expected one of ${options.join(', ')}');
    }
    final matched = matchInputKeyword(value.value, options);
    return matched == null
        ? InputValidation.reject('Expected one of ${options.join(', ')}')
        : InputValidation.accept(matched);
  }

  @override
  InputValue? parseText(String raw) => InputValue.text(raw);

  @override
  bool accepts(InputSpec<Object?> declared) =>
      declared is KeywordInputSpec ||
      declared is TextInputSpec ||
      super.accepts(declared);

  @override
  InputValue encode(String value) => InputValue.text(value);

  @override
  InputValue? normalize(Object? raw) => raw is String || raw is InputValue
      ? super.normalize(raw)
      : (raw == null ? null : InputValue.text('$raw'));

  @override
  Map<String, Object?> get _schemaFields => _tagSchema(
    'text',
    required: ['value'],
    fields: {
      'value': {
        'type': 'string',
        if (schemaOptions.isNotEmpty) 'enum': schemaOptions,
      },
    },
  );
}
