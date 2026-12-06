import 'package:fancad_core/fancad_core.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'input_value.freezed.dart';
part 'input_value.g.dart';

/// One value a command can receive, independent of where it came from.
///
/// This union is the single JSON contract for scripts, AI tool calls and MCP.
/// Every value carries its `kind`, so a bare list or number never has to be
/// guessed: a caller sends `{"kind":"point","x":0,"y":0}` instead of `[0, 0]`.
///
/// Command parameters advertise the same tagged shape through their input
/// spec, so the schema and the value a command receives cannot drift apart.
@Freezed(unionKey: 'kind')
sealed class InputValue with _$InputValue {
  /// Free text, a keyword, a layer or a block name.
  const factory InputValue.text(String value) = TextValue;

  /// A real number, integer, distance or angle in wire units.
  ///
  /// Angles are degrees on the wire; the spec converts to radians.
  const factory InputValue.number(num value) = NumberValue;

  /// A yes/no answer.
  const factory InputValue.boolean(bool value) = BooleanValue;

  /// A 2D coordinate.
  const factory InputValue.point(double x, double y) = PointValue;

  /// A run of vertices, also used by a rectangular window.
  const factory InputValue.points(@Vec2ListJson() List<Vec2> points) =
      PointsValue;

  /// One entity id.
  const factory InputValue.entity(int id) = EntityValue;

  /// A set of entity ids.
  const factory InputValue.selection(List<int> ids) = SelectionValue;

  /// An arbitrary JSON payload for plugin-defined parameters.
  const factory InputValue.json(Object? value) = JsonValue;

  factory InputValue.fromJson(Map<String, Object?> json) =>
      _$InputValueFromJson(json);
}

/// Encodes a vertex list as `[[x, y], ...]`.
class Vec2ListJson extends JsonConverter<List<Vec2>, List<List<num>>> {
  const Vec2ListJson();

  @override
  List<Vec2> fromJson(List<List<num>> json) => [
    for (final point in json) Vec2(point[0].toDouble(), point[1].toDouble()),
  ];

  @override
  List<List<num>> toJson(List<Vec2> object) => [
    for (final point in object) [point.x, point.y],
  ];
}
