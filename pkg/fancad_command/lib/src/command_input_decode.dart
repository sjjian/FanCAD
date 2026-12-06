part of 'command_input.dart';

/// Decodes one caller argument into the shared value model.
///
/// The tagged JSON is the contract. A plain string is the command-line token
/// form, which has no kind; the spec knows what its own token means. Raw
/// shorthand shapes are tagged by the host before the command starts.
InputValue? _decodeInputValue(Object? raw, InputSpec<Object?> spec) {
  if (raw == null) return null;
  if (raw is InputValue) return raw;

  if (raw is Map) {
    final kind = raw['kind'];
    if (kind is String) {
      try {
        return InputValue.fromJson(Map<String, Object?>.from(raw));
      } on Object {
        // A JSON parameter may legitimately carry a `kind` field of its own.
        // Only the known tagged variants are envelopes.
        return spec is JsonInputSpec ? InputValue.json(raw) : null;
      }
    }
  }

  if (raw is String) return spec.parseText(raw);
  return null;
}
