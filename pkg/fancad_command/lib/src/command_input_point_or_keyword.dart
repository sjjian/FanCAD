part of 'command_input.dart';

/// Waits for one point or one of [keywords].
class PointOrKeywordInputSpec extends InputSpec<PointOrKeyword> {
  const PointOrKeywordInputSpec({
    super.name,
    super.prompt,
    super.description,
    super.required,
    super.emptyPolicy = InputEmptyPolicy.finish,
    super.presentation,
    super.validator,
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
  String get wireName => 'point';

  @override
  InputValidation<PointOrKeyword> unwrap(InputValue value) => switch (value) {
    PointValue(:final x, :final y) => InputValidation.accept(
      PointOrKeyword.point(Vec2(x, y)),
    ),
    TextValue(:final value) =>
      keywords.isEmpty
          ? InputValidation.accept(PointOrKeyword.keyword(value))
          : switch (matchInputKeyword(value, keywords)) {
              final matched? => InputValidation.accept(
                PointOrKeyword.keyword(matched),
              ),
              null => InputValidation.reject(
                'Expected one of ${keywords.join(', ')}',
              ),
            },
    _ => InputValidation.reject('Expected a point or a keyword'),
  };

  @override
  InputValue? parseText(String raw) {
    final point = CommandArgs.parsePoint(raw);
    if (point != null) return InputValue.point(point.x, point.y);
    final keyword = matchInputKeyword(raw, keywords);
    return keyword == null ? null : InputValue.text(keyword);
  }

  @override
  bool accepts(InputSpec<Object?> declared) =>
      declared is PointInputSpec ||
      declared is KeywordInputSpec ||
      declared is TextInputSpec ||
      super.accepts(declared);

  @override
  InputValue encode(PointOrKeyword value) => value.isPoint
      ? InputValue.point(value.point!.x, value.point!.y)
      : InputValue.text(value.keyword!);

  @override
  InputValue? normalize(Object? raw) {
    if (raw is InputValue || raw is String) return super.normalize(raw);
    final point = CommandArgs.parsePoint(raw);
    return point == null ? null : InputValue.point(point.x, point.y);
  }

  @override
  Map<String, Object?> get _schemaFields => {
    'oneOf': [
      _tagSchema(
        'point',
        required: ['x', 'y'],
        fields: {
          'x': {'type': 'number'},
          'y': {'type': 'number'},
        },
      ),
      _tagSchema(
        'text',
        required: ['value'],
        fields: {
          'value': {'type': 'string'},
        },
      ),
    ],
  };
}
