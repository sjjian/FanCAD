part of 'command_input.dart';

/// Waits for text.
class TextInputSpec extends InputSpec<String> {
  const TextInputSpec({
    super.name,
    super.prompt,
    super.description,
    super.required,
    super.emptyPolicy,
    super.validator,
    super.defaultValue,
    this.nameMode = InputNameMode.free,
    this.candidates,
  });

  /// One text prompt for [message], with the usual default handling.
  TextInputSpec.prompt(
    String message, {
    String? name,
    String? defaultValue,
    InputNameMode nameMode = InputNameMode.free,
    InputCandidates? candidates,
    InputValidator<String>? validator,
  }) : this(
         name: name,
         prompt: message,
         defaultValue: defaultValue,
         nameMode: nameMode,
         candidates: candidates,
         validator: validator,
         emptyPolicy: defaultValue == null
             ? InputEmptyPolicy.invalid
             : InputEmptyPolicy.acceptDefault,
       );

  final InputNameMode nameMode;
  final InputCandidates? candidates;

  @override
  String get wireName => 'text';

  @override
  CommandPromptKind get kind => CommandPromptKind.text;

  @override
  InputValidation<String> unwrap(InputValue value) => switch (value) {
    TextValue(:final value) => InputValidation.accept(value),
    _ => InputValidation.reject('Expected text'),
  };

  @override
  InputValue? parseText(String raw) => InputValue.text(raw);

  /// A text prompt also accepts a declared choice, which is still a string.
  @override
  bool accepts(InputSpec<Object?> declared) =>
      declared is TextInputSpec ||
      declared is KeywordInputSpec ||
      super.accepts(declared);

  @override
  InputValue encode(String value) => InputValue.text(value);

  @override
  Map<String, Object?> get _schemaFields => _tagSchema(
    'text',
    required: ['value'],
    fields: {
      'value': {'type': 'string'},
    },
  );
}
