part of 'command_input.dart';

/// Waits for one entity id.
class EntityInputSpec extends InputSpec<int> {
  const EntityInputSpec({
    super.name,
    super.prompt,
    super.description,
    super.required,
    super.emptyPolicy,
    super.validator,
    super.defaultValue,
    this.filter,
  });

  /// One entity pick for [message].
  EntityInputSpec.prompt(
    String message, {
    String? name,
    SelectionFilter? filter,
  }) : this(name: name, prompt: message, filter: filter);

  final SelectionFilter? filter;

  @override
  String get wireName => 'entity';

  @override
  CommandPromptKind get kind => CommandPromptKind.selection;

  @override
  InputValidation<int> unwrap(InputValue value) => switch (value) {
    EntityValue(:final id) => InputValidation.accept(id),
    _ => InputValidation.reject('Expected one entity id'),
  };

  @override
  InputValue? parseText(String raw) {
    final id = int.tryParse(raw.trim());
    return id == null ? null : InputValue.entity(id);
  }

  @override
  InputValue encode(int value) => InputValue.entity(value);

  @override
  Map<String, Object?> get _schemaFields => _tagSchema(
    'entity',
    required: ['id'],
    fields: {
      'id': {'type': 'integer'},
    },
  );
}
