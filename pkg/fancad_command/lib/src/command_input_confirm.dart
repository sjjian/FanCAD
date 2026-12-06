part of 'command_input.dart';

/// Waits for a yes/no answer.
class ConfirmInputSpec extends InputSpec<bool> {
  const ConfirmInputSpec({
    super.name,
    super.prompt,
    super.description,
    super.required,
    super.emptyPolicy = InputEmptyPolicy.acceptDefault,
    super.presentation,
    super.validator,
    super.defaultValue = false,
  });

  /// One Yes/No prompt for [message].
  ConfirmInputSpec.prompt(
    String message, {
    String? name,
    bool defaultValue = false,
  }) : this(
         name: name,
         presentation: _prompt(
           message,
           options: const ['Yes', 'No'],
           defaultLabel: defaultValue ? 'Yes' : 'No',
         ),
         defaultValue: defaultValue,
       );

  @override
  String get wireName => 'boolean';

  @override
  InputValidation<bool> unwrap(InputValue value) => switch (value) {
    BooleanValue(:final value) => InputValidation.accept(value),
    _ => InputValidation.reject('Expected yes or no'),
  };

  @override
  InputValue? parseText(String raw) {
    final normalized = raw.trim().toLowerCase();
    if (const {'y', 'yes', 'true', '1', 'on'}.contains(normalized)) {
      return InputValue.boolean(true);
    }
    if (const {'n', 'no', 'false', '0', 'off'}.contains(normalized)) {
      return InputValue.boolean(false);
    }
    return null;
  }

  @override
  InputValue encode(bool value) => InputValue.boolean(value);

  @override
  Map<String, Object?> get _schemaFields => _tagSchema(
    'boolean',
    required: ['value'],
    fields: {
      'value': {'type': 'boolean'},
    },
  );
}
