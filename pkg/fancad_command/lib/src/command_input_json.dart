part of 'command_input.dart';

/// Carries a structured JSON value for plugins.
///
/// This type is schema-only: callers supply it as a parameter, and an
/// interactive run never has a text prompt for it.
class JsonInputSpec extends InputSpec<Object?> {
  const JsonInputSpec({
    super.name,
    super.prompt,
    super.description,
    super.required,
    super.emptyPolicy,
    super.presentation,
    super.validator,
    super.defaultValue,
  });

  @override
  String get wireName => 'json';

  @override
  InputValidation<Object?> unwrap(InputValue value) => switch (value) {
    JsonValue(:final value) => InputValidation.accept(value),
    _ => InputValidation.reject('Expected a JSON value'),
  };

  @override
  InputValue? parseText(String raw) {
    if (raw.trim().isEmpty) return null;
    try {
      return InputValue.json(jsonDecode(raw));
    } on FormatException {
      return null;
    }
  }

  @override
  InputValue encode(Object? value) => InputValue.json(value);

  @override
  InputValue? normalize(Object? raw) =>
      raw is InputValue ? raw : (raw == null ? null : InputValue.json(raw));

  @override
  Map<String, Object?> get _schemaFields => _tagSchema(
    'json',
    required: ['value'],
    fields: {'value': <String, Object?>{}},
  );
}
