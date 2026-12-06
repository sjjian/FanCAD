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
    final parsed = CommandArgs({'v': raw}).boolean('v');
    return parsed == null ? null : InputValue.boolean(parsed);
  }

  @override
  Map<String, Object?> get _schemaFields => {'type': 'boolean'};
}
