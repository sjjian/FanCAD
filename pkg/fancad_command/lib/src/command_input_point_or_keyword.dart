part of 'command_input.dart';

/// Waits for one point or one of [keywords].
class PointOrKeywordInputSpec extends InputSpec<PointOrKeyword> {
  const PointOrKeywordInputSpec({
    super.name,
    super.prompt,
    super.type = ParamType.point,
    super.description,
    super.required,
    super.emptyPolicy = InputEmptyPolicy.finish,
    super.presentation,
    super.validator,
    super.paramTypes = const {
      ParamType.point,
      ParamType.choice,
      ParamType.text,
    },
    super.defaultValue,
    this.basePoint,
    this.keywords = const [],
    this.preview,
    this.markers = const [],
  });

  /// One prompt that accepts a point or one of [keywords].
  PointOrKeywordInputSpec.prompt(
    String message, {
    String? name,
    Vec2? basePoint,
    List<String> keywords = const [],
    PreviewBuilder? preview,
    List<Vec2> markers = const [],
  }) : this(
         name: name,
         presentation: _prompt(message, options: keywords),
         basePoint: basePoint,
         keywords: keywords,
         preview: preview,
         markers: markers,
       );

  final Vec2? basePoint;
  final List<String> keywords;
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
