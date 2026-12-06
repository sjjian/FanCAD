part of 'command_input.dart';

/// Carries a structured JSON value for plugins.
///
/// This type is schema-only: callers supply it as a parameter, and an
/// interactive run never has a text prompt for it.
class JsonInputSpec extends InputSpec<Object?> {
  const JsonInputSpec({
    super.name,
    super.prompt,
    super.type = ParamType.json,
    super.description,
    super.required,
    super.emptyPolicy,
    super.presentation,
    super.validator,
    super.paramTypes = const {ParamType.json},
    super.defaultValue,
  });
  @override
  Map<String, Object?> get _schemaFields => {'type': 'object'};
}
