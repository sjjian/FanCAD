part of 'command_input.dart';

/// Waits for a length, entered as a number or picked as two points.
class DistanceInputSpec extends InputSpec<double> {
  const DistanceInputSpec({
    super.name,
    super.prompt,
    super.type = ParamType.distance,
    super.description,
    super.required,
    super.emptyPolicy,
    super.presentation,
    super.validator,
    super.paramTypes = const {ParamType.distance, ParamType.number},
    super.defaultValue,
    this.basePoint,
    this.preview,
    this.markers = const [],
    this.min,
    this.max,
  });

  /// One length prompt for [message].
  DistanceInputSpec.prompt(
    String message, {
    String? name,
    Vec2? basePoint,
    PreviewBuilder? preview,
    List<Vec2> markers = const [],
  }) : this(
         name: name,
         presentation: _prompt(message),
         basePoint: basePoint,
         preview: preview,
         markers: markers,
       );

  final Vec2? basePoint;
  final PreviewBuilder? preview;
  final List<Vec2> markers;

  @override
  final num? min;

  @override
  final num? max;

  @override
  Map<String, Object?> get _schemaFields => {
    'type': 'number',
    if (min != null) 'minimum': min,
    if (max != null) 'maximum': max,
  };
}
