part of 'command_input.dart';

/// Waits for a yes/no answer.
class ConfirmInputSpec extends InputSpec<bool> {
  const ConfirmInputSpec({
    super.name,
    super.prompt,
    super.type = ParamType.boolean,
    super.description,
    super.required,
    super.emptyPolicy = InputEmptyPolicy.acceptDefault,
    super.presentation,
    super.validator,
    super.paramTypes = const {ParamType.boolean},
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
  Map<String, Object?> get _schemaFields => {'type': 'boolean'};
}
