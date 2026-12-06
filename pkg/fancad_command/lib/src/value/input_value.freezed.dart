// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'input_value.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
InputValue _$InputValueFromJson(
  Map<String, dynamic> json
) {
        switch (json['kind']) {
                  case 'text':
          return TextValue.fromJson(
            json
          );
                case 'number':
          return NumberValue.fromJson(
            json
          );
                case 'boolean':
          return BooleanValue.fromJson(
            json
          );
                case 'point':
          return PointValue.fromJson(
            json
          );
                case 'points':
          return PointsValue.fromJson(
            json
          );
                case 'entity':
          return EntityValue.fromJson(
            json
          );
                case 'selection':
          return SelectionValue.fromJson(
            json
          );
                case 'json':
          return JsonValue.fromJson(
            json
          );
        
          default:
            throw CheckedFromJsonException(
  json,
  'kind',
  'InputValue',
  'Invalid union type "${json['kind']}"!'
);
        }
      
}

/// @nodoc
mixin _$InputValue {



  /// Serializes this InputValue to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is InputValue);
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'InputValue()';
}


}

/// @nodoc
class $InputValueCopyWith<$Res>  {
$InputValueCopyWith(InputValue _, $Res Function(InputValue) __);
}


/// Adds pattern-matching-related methods to [InputValue].
extension InputValuePatterns on InputValue {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( TextValue value)?  text,TResult Function( NumberValue value)?  number,TResult Function( BooleanValue value)?  boolean,TResult Function( PointValue value)?  point,TResult Function( PointsValue value)?  points,TResult Function( EntityValue value)?  entity,TResult Function( SelectionValue value)?  selection,TResult Function( JsonValue value)?  json,required TResult orElse(),}){
final _that = this;
switch (_that) {
case TextValue() when text != null:
return text(_that);case NumberValue() when number != null:
return number(_that);case BooleanValue() when boolean != null:
return boolean(_that);case PointValue() when point != null:
return point(_that);case PointsValue() when points != null:
return points(_that);case EntityValue() when entity != null:
return entity(_that);case SelectionValue() when selection != null:
return selection(_that);case JsonValue() when json != null:
return json(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( TextValue value)  text,required TResult Function( NumberValue value)  number,required TResult Function( BooleanValue value)  boolean,required TResult Function( PointValue value)  point,required TResult Function( PointsValue value)  points,required TResult Function( EntityValue value)  entity,required TResult Function( SelectionValue value)  selection,required TResult Function( JsonValue value)  json,}){
final _that = this;
switch (_that) {
case TextValue():
return text(_that);case NumberValue():
return number(_that);case BooleanValue():
return boolean(_that);case PointValue():
return point(_that);case PointsValue():
return points(_that);case EntityValue():
return entity(_that);case SelectionValue():
return selection(_that);case JsonValue():
return json(_that);}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( TextValue value)?  text,TResult? Function( NumberValue value)?  number,TResult? Function( BooleanValue value)?  boolean,TResult? Function( PointValue value)?  point,TResult? Function( PointsValue value)?  points,TResult? Function( EntityValue value)?  entity,TResult? Function( SelectionValue value)?  selection,TResult? Function( JsonValue value)?  json,}){
final _that = this;
switch (_that) {
case TextValue() when text != null:
return text(_that);case NumberValue() when number != null:
return number(_that);case BooleanValue() when boolean != null:
return boolean(_that);case PointValue() when point != null:
return point(_that);case PointsValue() when points != null:
return points(_that);case EntityValue() when entity != null:
return entity(_that);case SelectionValue() when selection != null:
return selection(_that);case JsonValue() when json != null:
return json(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( String value)?  text,TResult Function( num value)?  number,TResult Function( bool value)?  boolean,TResult Function( double x,  double y)?  point,TResult Function(@Vec2ListJson()  List<Vec2> points)?  points,TResult Function( int id)?  entity,TResult Function( List<int> ids)?  selection,TResult Function( Object? value)?  json,required TResult orElse(),}) {final _that = this;
switch (_that) {
case TextValue() when text != null:
return text(_that.value);case NumberValue() when number != null:
return number(_that.value);case BooleanValue() when boolean != null:
return boolean(_that.value);case PointValue() when point != null:
return point(_that.x,_that.y);case PointsValue() when points != null:
return points(_that.points);case EntityValue() when entity != null:
return entity(_that.id);case SelectionValue() when selection != null:
return selection(_that.ids);case JsonValue() when json != null:
return json(_that.value);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( String value)  text,required TResult Function( num value)  number,required TResult Function( bool value)  boolean,required TResult Function( double x,  double y)  point,required TResult Function(@Vec2ListJson()  List<Vec2> points)  points,required TResult Function( int id)  entity,required TResult Function( List<int> ids)  selection,required TResult Function( Object? value)  json,}) {final _that = this;
switch (_that) {
case TextValue():
return text(_that.value);case NumberValue():
return number(_that.value);case BooleanValue():
return boolean(_that.value);case PointValue():
return point(_that.x,_that.y);case PointsValue():
return points(_that.points);case EntityValue():
return entity(_that.id);case SelectionValue():
return selection(_that.ids);case JsonValue():
return json(_that.value);}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( String value)?  text,TResult? Function( num value)?  number,TResult? Function( bool value)?  boolean,TResult? Function( double x,  double y)?  point,TResult? Function(@Vec2ListJson()  List<Vec2> points)?  points,TResult? Function( int id)?  entity,TResult? Function( List<int> ids)?  selection,TResult? Function( Object? value)?  json,}) {final _that = this;
switch (_that) {
case TextValue() when text != null:
return text(_that.value);case NumberValue() when number != null:
return number(_that.value);case BooleanValue() when boolean != null:
return boolean(_that.value);case PointValue() when point != null:
return point(_that.x,_that.y);case PointsValue() when points != null:
return points(_that.points);case EntityValue() when entity != null:
return entity(_that.id);case SelectionValue() when selection != null:
return selection(_that.ids);case JsonValue() when json != null:
return json(_that.value);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class TextValue implements InputValue {
  const TextValue(this.value, {final  String? $type}): $type = $type ?? 'text';
  factory TextValue.fromJson(Map<String, dynamic> json) => _$TextValueFromJson(json);

 final  String value;

@JsonKey(name: 'kind')
final String $type;


/// Create a copy of InputValue
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TextValueCopyWith<TextValue> get copyWith => _$TextValueCopyWithImpl<TextValue>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$TextValueToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TextValue&&(identical(other.value, value) || other.value == value));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,value);

@override
String toString() {
  return 'InputValue.text(value: $value)';
}


}

/// @nodoc
abstract mixin class $TextValueCopyWith<$Res> implements $InputValueCopyWith<$Res> {
  factory $TextValueCopyWith(TextValue value, $Res Function(TextValue) _then) = _$TextValueCopyWithImpl;
@useResult
$Res call({
 String value
});




}
/// @nodoc
class _$TextValueCopyWithImpl<$Res>
    implements $TextValueCopyWith<$Res> {
  _$TextValueCopyWithImpl(this._self, this._then);

  final TextValue _self;
  final $Res Function(TextValue) _then;

/// Create a copy of InputValue
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? value = null,}) {
  return _then(TextValue(
null == value ? _self.value : value // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc
@JsonSerializable()

class NumberValue implements InputValue {
  const NumberValue(this.value, {final  String? $type}): $type = $type ?? 'number';
  factory NumberValue.fromJson(Map<String, dynamic> json) => _$NumberValueFromJson(json);

 final  num value;

@JsonKey(name: 'kind')
final String $type;


/// Create a copy of InputValue
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$NumberValueCopyWith<NumberValue> get copyWith => _$NumberValueCopyWithImpl<NumberValue>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$NumberValueToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is NumberValue&&(identical(other.value, value) || other.value == value));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,value);

@override
String toString() {
  return 'InputValue.number(value: $value)';
}


}

/// @nodoc
abstract mixin class $NumberValueCopyWith<$Res> implements $InputValueCopyWith<$Res> {
  factory $NumberValueCopyWith(NumberValue value, $Res Function(NumberValue) _then) = _$NumberValueCopyWithImpl;
@useResult
$Res call({
 num value
});




}
/// @nodoc
class _$NumberValueCopyWithImpl<$Res>
    implements $NumberValueCopyWith<$Res> {
  _$NumberValueCopyWithImpl(this._self, this._then);

  final NumberValue _self;
  final $Res Function(NumberValue) _then;

/// Create a copy of InputValue
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? value = null,}) {
  return _then(NumberValue(
null == value ? _self.value : value // ignore: cast_nullable_to_non_nullable
as num,
  ));
}


}

/// @nodoc
@JsonSerializable()

class BooleanValue implements InputValue {
  const BooleanValue(this.value, {final  String? $type}): $type = $type ?? 'boolean';
  factory BooleanValue.fromJson(Map<String, dynamic> json) => _$BooleanValueFromJson(json);

 final  bool value;

@JsonKey(name: 'kind')
final String $type;


/// Create a copy of InputValue
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BooleanValueCopyWith<BooleanValue> get copyWith => _$BooleanValueCopyWithImpl<BooleanValue>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BooleanValueToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BooleanValue&&(identical(other.value, value) || other.value == value));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,value);

@override
String toString() {
  return 'InputValue.boolean(value: $value)';
}


}

/// @nodoc
abstract mixin class $BooleanValueCopyWith<$Res> implements $InputValueCopyWith<$Res> {
  factory $BooleanValueCopyWith(BooleanValue value, $Res Function(BooleanValue) _then) = _$BooleanValueCopyWithImpl;
@useResult
$Res call({
 bool value
});




}
/// @nodoc
class _$BooleanValueCopyWithImpl<$Res>
    implements $BooleanValueCopyWith<$Res> {
  _$BooleanValueCopyWithImpl(this._self, this._then);

  final BooleanValue _self;
  final $Res Function(BooleanValue) _then;

/// Create a copy of InputValue
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? value = null,}) {
  return _then(BooleanValue(
null == value ? _self.value : value // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc
@JsonSerializable()

class PointValue implements InputValue {
  const PointValue(this.x, this.y, {final  String? $type}): $type = $type ?? 'point';
  factory PointValue.fromJson(Map<String, dynamic> json) => _$PointValueFromJson(json);

 final  double x;
 final  double y;

@JsonKey(name: 'kind')
final String $type;


/// Create a copy of InputValue
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PointValueCopyWith<PointValue> get copyWith => _$PointValueCopyWithImpl<PointValue>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PointValueToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PointValue&&(identical(other.x, x) || other.x == x)&&(identical(other.y, y) || other.y == y));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,x,y);

@override
String toString() {
  return 'InputValue.point(x: $x, y: $y)';
}


}

/// @nodoc
abstract mixin class $PointValueCopyWith<$Res> implements $InputValueCopyWith<$Res> {
  factory $PointValueCopyWith(PointValue value, $Res Function(PointValue) _then) = _$PointValueCopyWithImpl;
@useResult
$Res call({
 double x, double y
});




}
/// @nodoc
class _$PointValueCopyWithImpl<$Res>
    implements $PointValueCopyWith<$Res> {
  _$PointValueCopyWithImpl(this._self, this._then);

  final PointValue _self;
  final $Res Function(PointValue) _then;

/// Create a copy of InputValue
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? x = null,Object? y = null,}) {
  return _then(PointValue(
null == x ? _self.x : x // ignore: cast_nullable_to_non_nullable
as double,null == y ? _self.y : y // ignore: cast_nullable_to_non_nullable
as double,
  ));
}


}

/// @nodoc
@JsonSerializable()

class PointsValue implements InputValue {
  const PointsValue(@Vec2ListJson() final  List<Vec2> points, {final  String? $type}): _points = points,$type = $type ?? 'points';
  factory PointsValue.fromJson(Map<String, dynamic> json) => _$PointsValueFromJson(json);

 final  List<Vec2> _points;
@Vec2ListJson() List<Vec2> get points {
  if (_points is EqualUnmodifiableListView) return _points;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_points);
}


@JsonKey(name: 'kind')
final String $type;


/// Create a copy of InputValue
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PointsValueCopyWith<PointsValue> get copyWith => _$PointsValueCopyWithImpl<PointsValue>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PointsValueToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PointsValue&&const DeepCollectionEquality().equals(other._points, _points));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(_points));

@override
String toString() {
  return 'InputValue.points(points: $points)';
}


}

/// @nodoc
abstract mixin class $PointsValueCopyWith<$Res> implements $InputValueCopyWith<$Res> {
  factory $PointsValueCopyWith(PointsValue value, $Res Function(PointsValue) _then) = _$PointsValueCopyWithImpl;
@useResult
$Res call({
@Vec2ListJson() List<Vec2> points
});




}
/// @nodoc
class _$PointsValueCopyWithImpl<$Res>
    implements $PointsValueCopyWith<$Res> {
  _$PointsValueCopyWithImpl(this._self, this._then);

  final PointsValue _self;
  final $Res Function(PointsValue) _then;

/// Create a copy of InputValue
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? points = null,}) {
  return _then(PointsValue(
null == points ? _self._points : points // ignore: cast_nullable_to_non_nullable
as List<Vec2>,
  ));
}


}

/// @nodoc
@JsonSerializable()

class EntityValue implements InputValue {
  const EntityValue(this.id, {final  String? $type}): $type = $type ?? 'entity';
  factory EntityValue.fromJson(Map<String, dynamic> json) => _$EntityValueFromJson(json);

 final  int id;

@JsonKey(name: 'kind')
final String $type;


/// Create a copy of InputValue
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$EntityValueCopyWith<EntityValue> get copyWith => _$EntityValueCopyWithImpl<EntityValue>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$EntityValueToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is EntityValue&&(identical(other.id, id) || other.id == id));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id);

@override
String toString() {
  return 'InputValue.entity(id: $id)';
}


}

/// @nodoc
abstract mixin class $EntityValueCopyWith<$Res> implements $InputValueCopyWith<$Res> {
  factory $EntityValueCopyWith(EntityValue value, $Res Function(EntityValue) _then) = _$EntityValueCopyWithImpl;
@useResult
$Res call({
 int id
});




}
/// @nodoc
class _$EntityValueCopyWithImpl<$Res>
    implements $EntityValueCopyWith<$Res> {
  _$EntityValueCopyWithImpl(this._self, this._then);

  final EntityValue _self;
  final $Res Function(EntityValue) _then;

/// Create a copy of InputValue
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? id = null,}) {
  return _then(EntityValue(
null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc
@JsonSerializable()

class SelectionValue implements InputValue {
  const SelectionValue(final  List<int> ids, {final  String? $type}): _ids = ids,$type = $type ?? 'selection';
  factory SelectionValue.fromJson(Map<String, dynamic> json) => _$SelectionValueFromJson(json);

 final  List<int> _ids;
 List<int> get ids {
  if (_ids is EqualUnmodifiableListView) return _ids;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_ids);
}


@JsonKey(name: 'kind')
final String $type;


/// Create a copy of InputValue
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SelectionValueCopyWith<SelectionValue> get copyWith => _$SelectionValueCopyWithImpl<SelectionValue>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$SelectionValueToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SelectionValue&&const DeepCollectionEquality().equals(other._ids, _ids));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(_ids));

@override
String toString() {
  return 'InputValue.selection(ids: $ids)';
}


}

/// @nodoc
abstract mixin class $SelectionValueCopyWith<$Res> implements $InputValueCopyWith<$Res> {
  factory $SelectionValueCopyWith(SelectionValue value, $Res Function(SelectionValue) _then) = _$SelectionValueCopyWithImpl;
@useResult
$Res call({
 List<int> ids
});




}
/// @nodoc
class _$SelectionValueCopyWithImpl<$Res>
    implements $SelectionValueCopyWith<$Res> {
  _$SelectionValueCopyWithImpl(this._self, this._then);

  final SelectionValue _self;
  final $Res Function(SelectionValue) _then;

/// Create a copy of InputValue
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? ids = null,}) {
  return _then(SelectionValue(
null == ids ? _self._ids : ids // ignore: cast_nullable_to_non_nullable
as List<int>,
  ));
}


}

/// @nodoc
@JsonSerializable()

class JsonValue implements InputValue {
  const JsonValue(this.value, {final  String? $type}): $type = $type ?? 'json';
  factory JsonValue.fromJson(Map<String, dynamic> json) => _$JsonValueFromJson(json);

 final  Object? value;

@JsonKey(name: 'kind')
final String $type;


/// Create a copy of InputValue
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$JsonValueCopyWith<JsonValue> get copyWith => _$JsonValueCopyWithImpl<JsonValue>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$JsonValueToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is JsonValue&&const DeepCollectionEquality().equals(other.value, value));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(value));

@override
String toString() {
  return 'InputValue.json(value: $value)';
}


}

/// @nodoc
abstract mixin class $JsonValueCopyWith<$Res> implements $InputValueCopyWith<$Res> {
  factory $JsonValueCopyWith(JsonValue value, $Res Function(JsonValue) _then) = _$JsonValueCopyWithImpl;
@useResult
$Res call({
 Object? value
});




}
/// @nodoc
class _$JsonValueCopyWithImpl<$Res>
    implements $JsonValueCopyWith<$Res> {
  _$JsonValueCopyWithImpl(this._self, this._then);

  final JsonValue _self;
  final $Res Function(JsonValue) _then;

/// Create a copy of InputValue
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? value = freezed,}) {
  return _then(JsonValue(
freezed == value ? _self.value : value ,
  ));
}


}

// dart format on
