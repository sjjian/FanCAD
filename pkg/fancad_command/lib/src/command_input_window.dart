part of 'command_input.dart';

/// Waits for a rectangular window.
class WindowInputSpec extends InputSpec<Bounds2> {
  const WindowInputSpec({
    super.name,
    super.prompt,
    super.type = ParamType.points,
    super.description,
    super.required,
    super.emptyPolicy,
    super.presentation,
    super.validator,
    super.paramTypes = const {ParamType.point},
    super.defaultValue,
    this.preview,
  });

  /// One window prompt for [message].
  WindowInputSpec.prompt(
    String message, {
    String? name,
    PreviewBuilder? preview,
  }) : this(name: name, presentation: _prompt(message), preview: preview);

  final PreviewBuilder? preview;

  @override
  Map<String, Object?> get _schemaFields => {
    'type': 'array',
    'minItems': 2,
    'items': {
      'type': 'array',
      'items': {'type': 'number'},
      'minItems': 2,
      'maxItems': 2,
    },
    'description': '$_schemaDescription as [[x, y], [x, y], ...]',
  };
}
