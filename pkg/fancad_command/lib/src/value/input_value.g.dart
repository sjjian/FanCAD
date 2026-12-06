// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'input_value.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

TextValue _$TextValueFromJson(Map<String, dynamic> json) =>
    TextValue(json['value'] as String, $type: json['kind'] as String?);

Map<String, dynamic> _$TextValueToJson(TextValue instance) => <String, dynamic>{
  'value': instance.value,
  'kind': instance.$type,
};

NumberValue _$NumberValueFromJson(Map<String, dynamic> json) =>
    NumberValue(json['value'] as num, $type: json['kind'] as String?);

Map<String, dynamic> _$NumberValueToJson(NumberValue instance) =>
    <String, dynamic>{'value': instance.value, 'kind': instance.$type};

BooleanValue _$BooleanValueFromJson(Map<String, dynamic> json) =>
    BooleanValue(json['value'] as bool, $type: json['kind'] as String?);

Map<String, dynamic> _$BooleanValueToJson(BooleanValue instance) =>
    <String, dynamic>{'value': instance.value, 'kind': instance.$type};

PointValue _$PointValueFromJson(Map<String, dynamic> json) => PointValue(
  (json['x'] as num).toDouble(),
  (json['y'] as num).toDouble(),
  $type: json['kind'] as String?,
);

Map<String, dynamic> _$PointValueToJson(PointValue instance) =>
    <String, dynamic>{'x': instance.x, 'y': instance.y, 'kind': instance.$type};

PointsValue _$PointsValueFromJson(Map<String, dynamic> json) => PointsValue(
  const Vec2ListJson().fromJson(json['points'] as List<List<double>>),
  $type: json['kind'] as String?,
);

Map<String, dynamic> _$PointsValueToJson(PointsValue instance) =>
    <String, dynamic>{
      'points': const Vec2ListJson().toJson(instance.points),
      'kind': instance.$type,
    };

EntityValue _$EntityValueFromJson(Map<String, dynamic> json) =>
    EntityValue((json['id'] as num).toInt(), $type: json['kind'] as String?);

Map<String, dynamic> _$EntityValueToJson(EntityValue instance) =>
    <String, dynamic>{'id': instance.id, 'kind': instance.$type};

SelectionValue _$SelectionValueFromJson(Map<String, dynamic> json) =>
    SelectionValue(
      (json['ids'] as List<dynamic>).map((e) => (e as num).toInt()).toList(),
      $type: json['kind'] as String?,
    );

Map<String, dynamic> _$SelectionValueToJson(SelectionValue instance) =>
    <String, dynamic>{'ids': instance.ids, 'kind': instance.$type};

JsonValue _$JsonValueFromJson(Map<String, dynamic> json) =>
    JsonValue(json['value'], $type: json['kind'] as String?);

Map<String, dynamic> _$JsonValueToJson(JsonValue instance) => <String, dynamic>{
  'value': instance.value,
  'kind': instance.$type,
};
