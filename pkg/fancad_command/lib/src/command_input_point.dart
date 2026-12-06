part of 'command_input.dart';

/// Waits for one point.
class PointInputSpec extends InputSpec<Vec2> {
  const PointInputSpec({
    super.name,
    super.prompt,
    super.type = ParamType.point,
    super.description,
    super.required,
    super.emptyPolicy,
    super.presentation,
    super.validator,
    super.paramTypes = const {ParamType.point},
    super.defaultValue,
    this.basePoint,
    this.preview,
    this.markers = const [],
  });

  /// One crosshair prompt for [message].
  PointInputSpec.prompt(
    String message, {
    String? name,
    Vec2? basePoint,
    PreviewBuilder? preview,
    List<Vec2> markers = const [],
    InputEmptyPolicy emptyPolicy = InputEmptyPolicy.invalid,
  }) : this(
         name: name,
         presentation: _prompt(message),
         basePoint: basePoint,
         preview: preview,
         markers: markers,
         emptyPolicy: emptyPolicy,
       );

  final Vec2? basePoint;
  final PreviewBuilder? preview;
  final List<Vec2> markers;

  @override
  Map<String, Object?> get _schemaFields => {
    'type': 'array',
    'items': {'type': 'number'},
    'minItems': 2,
    'maxItems': 2,
    'description': '$_schemaDescription as [x, y] in drawing units',
  };
}
