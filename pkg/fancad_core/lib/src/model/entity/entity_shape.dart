part of 'entity.dart';

/// A SHX shape inserted from a shape file.
///
/// The glyph lives in an external SHX file. When the renderer has that font
/// loaded, [emit] strokes the glyph; otherwise the entity still preserves its
/// placement, size, rotation, shape number and style so a legacy drawing can
/// be saved without losing the reference.
@JsonSerializable(
  createFactory: false,
  includeIfNull: false,
  ignoreUnannotated: true,
)
final class ShapeEntity extends CadEntity {
  const ShapeEntity({
    required super.id,
    super.props = EntityProps.defaults,
    required this.position,
    this.size = 1,
    this.rotation = 0,
    this.widthFactor = 1,
    this.obliqueAngle = 0,
    this.shapeNumber = 0,
    this.styleName = 'Standard',
  });

  static ShapeEntity fromGeometry(
    int id,
    EntityProps props,
    Map<String, Object?> json,
  ) => ShapeEntity(
    id: id,
    props: props,
    position: _point(json['position']),
    size: (json['size'] as num?)?.toDouble() ?? 1,
    rotation: (json['rotation'] as num?)?.toDouble() ?? 0,
    widthFactor: (json['widthFactor'] as num?)?.toDouble() ?? 1,
    obliqueAngle: (json['oblique'] as num?)?.toDouble() ?? 0,
    shapeNumber: (json['shapeNumber'] as num?)?.toInt() ?? 0,
    styleName: json['style'] as String? ?? 'Standard',
  );

  @JsonKey(toJson: vec2ToJson)
  final Vec2 position;

  /// Glyph size in drawing units. The DWG field is documented as "size" from
  /// R13 and as "scale" before it.
  @JsonKey(toJson: omitOne)
  final double size;

  /// Radians, counter-clockwise.
  @JsonKey(toJson: omitZero)
  final double rotation;

  @JsonKey(toJson: omitOne)
  final double widthFactor;

  @JsonKey(name: 'oblique', toJson: omitZero)
  final double obliqueAngle;

  /// Index of the shape inside the SHX file named by [styleName].
  @JsonKey(toJson: omitZero)
  final int shapeNumber;

  /// The STYLE record that names the shape file.
  @JsonKey(name: 'style')
  final String styleName;

  @override
  EntityKind get kind => EntityKind.shape;

  @override
  void emit(EmitContext context, GeometrySink sink) {
    if (size <= 0) return;
    final def = context.styles.textStyle(styleName);
    final font = context.shxFonts.lookup(def.fontFamily);
    final glyph = font?.glyph(shapeNumber);
    if (glyph == null) return;
    final strokes = font!.layoutGlyph(
      glyph,
      origin: position,
      height: size,
      rotation: rotation,
      widthFactor: widthFactor * def.widthFactor,
      obliqueAngle: obliqueAngle,
    );
    if (strokes.isEmpty) return;
    final style = context.styleFor(props);
    for (final stroke in strokes) {
      if (stroke.length < 2) continue;
      final xy = Float64List(stroke.length * 2);
      for (var i = 0; i < stroke.length; i++) {
        xy[i * 2] = stroke[i].x;
        xy[i * 2 + 1] = stroke[i].y;
      }
      sink.polyline(context.applyBuffer(xy), style);
    }
  }

  @override
  void emitObjectSnaps(ObjectSnapSink sink) => sink.node(position);

  @override
  Bounds2 computeBounds({
    BlockLookup blocks = BlockLookup.empty,
    double tolerance = 1e-3,
  }) {
    if (size <= 0) return Bounds2.empty();
    final scale = size.abs();
    // A shape glyph can extend past its insertion cell when it is rotated,
    // slanted, or has a wide width factor. Keep the bound conservative rather
    // than culling a visible glyph, but rotate an origin-anchored box instead
    // of returning a fixed square in world axes.
    final slant = obliqueAngle.abs() < math.pi / 2
        ? math.tan(obliqueAngle).abs()
        : 1.0;
    final width = scale * (widthFactor.abs() + slant + 0.25);
    final height = scale * 1.5;
    final rotationMatrix = Mat3.rotation(rotation);
    var bounds = Bounds2.empty();
    for (final corner in [
      Vec2(0, -scale * 0.5),
      Vec2(width, -scale * 0.5),
      Vec2(width, height),
      Vec2(0, height),
    ]) {
      final point = position + rotationMatrix.transformDirection(corner);
      bounds = bounds.expandToInclude(point.x, point.y);
    }
    return bounds;
  }

  @override
  ShapeEntity withId(int id) => ShapeEntity(
    id: id,
    props: props,
    position: position,
    size: size,
    rotation: rotation,
    widthFactor: widthFactor,
    obliqueAngle: obliqueAngle,
    shapeNumber: shapeNumber,
    styleName: styleName,
  );

  @override
  ShapeEntity withProps(EntityProps props) => ShapeEntity(
    id: id,
    props: props,
    position: position,
    size: size,
    rotation: rotation,
    widthFactor: widthFactor,
    obliqueAngle: obliqueAngle,
    shapeNumber: shapeNumber,
    styleName: styleName,
  );

  @override
  ShapeEntity transformed(Mat3 matrix) {
    final rotated = matrix.transformDirection(Vec2(1, 0));
    final mirrored = matrix.determinant < 0;
    return ShapeEntity(
      id: id,
      props: props,
      position: matrix.transform(position),
      size: size * rotated.length,
      rotation:
          rotation +
          math.atan2(rotated.y, rotated.x) +
          (mirrored ? math.pi : 0),
      // A negative width factor mirrors the glyph in its local frame; the
      // half-turn above turns that into a reflection across the transformed
      // y axis. The shear must flip too, or a slanted glyph leans the wrong
      // way after the reflection.
      widthFactor: mirrored ? -widthFactor : widthFactor,
      obliqueAngle: mirrored ? -obliqueAngle : obliqueAngle,
      shapeNumber: shapeNumber,
      styleName: styleName,
    );
  }

  @override
  List<Vec2> grips() => [position];

  @override
  ShapeEntity withGrip(int index, Vec2 target) => ShapeEntity(
    id: id,
    props: props,
    position: index == 0 ? target : position,
    size: size,
    rotation: rotation,
    widthFactor: widthFactor,
    obliqueAngle: obliqueAngle,
    shapeNumber: shapeNumber,
    styleName: styleName,
  );

  @override
  CadEntity? stretchBy(Bounds2 window, Vec2 delta) {
    if (delta.lengthSquared < 1e-20) return null;
    return _inStretchWindow(window, position)
        ? transformed(Mat3.translation(delta.x, delta.y))
        : null;
  }

  @override
  Map<String, Object?> geometryToJson() => _$ShapeEntityToJson(this);
}
