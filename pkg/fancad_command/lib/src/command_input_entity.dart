part of 'command_input.dart';

/// Waits for one entity id.
class EntityInputSpec extends InputSpec<int> {
  const EntityInputSpec({
    super.name,
    super.prompt,
    super.type = ParamType.entity,
    super.description,
    super.required,
    super.emptyPolicy,
    super.presentation,
    super.validator,
    super.paramTypes = const {ParamType.entity},
    super.defaultValue,
    this.filter,
  });

  /// One entity pick for [message].
  EntityInputSpec.prompt(
    String message, {
    String? name,
    SelectionFilter? filter,
  }) : this(name: name, presentation: _prompt(message), filter: filter);

  final SelectionFilter? filter;
  @override
  Map<String, Object?> get _schemaFields => {'type': 'integer'};
}
