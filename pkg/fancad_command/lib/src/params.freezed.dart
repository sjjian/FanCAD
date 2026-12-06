// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'params.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$CommandParams {

 Map<String, Object?> get values; ChangeSource get source; bool get interactive;
/// Create a copy of CommandParams
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommandParamsCopyWith<CommandParams> get copyWith => _$CommandParamsCopyWithImpl<CommandParams>(this as CommandParams, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CommandParams&&const DeepCollectionEquality().equals(other.values, values)&&(identical(other.source, source) || other.source == source)&&(identical(other.interactive, interactive) || other.interactive == interactive));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(values),source,interactive);



}

/// @nodoc
abstract mixin class $CommandParamsCopyWith<$Res>  {
  factory $CommandParamsCopyWith(CommandParams value, $Res Function(CommandParams) _then) = _$CommandParamsCopyWithImpl;
@useResult
$Res call({
 Map<String, Object?> values, ChangeSource source, bool interactive
});




}
/// @nodoc
class _$CommandParamsCopyWithImpl<$Res>
    implements $CommandParamsCopyWith<$Res> {
  _$CommandParamsCopyWithImpl(this._self, this._then);

  final CommandParams _self;
  final $Res Function(CommandParams) _then;

/// Create a copy of CommandParams
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? values = null,Object? source = null,Object? interactive = null,}) {
  return _then(_self.copyWith(
values: null == values ? _self.values : values // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,source: null == source ? _self.source : source // ignore: cast_nullable_to_non_nullable
as ChangeSource,interactive: null == interactive ? _self.interactive : interactive // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [CommandParams].
extension CommandParamsPatterns on CommandParams {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CommandParams value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CommandParams() when $default != null:
return $default(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CommandParams value)  $default,){
final _that = this;
switch (_that) {
case _CommandParams():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CommandParams value)?  $default,){
final _that = this;
switch (_that) {
case _CommandParams() when $default != null:
return $default(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( Map<String, Object?> values,  ChangeSource source,  bool interactive)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CommandParams() when $default != null:
return $default(_that.values,_that.source,_that.interactive);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( Map<String, Object?> values,  ChangeSource source,  bool interactive)  $default,) {final _that = this;
switch (_that) {
case _CommandParams():
return $default(_that.values,_that.source,_that.interactive);case _:
  throw StateError('Unexpected subclass');

}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( Map<String, Object?> values,  ChangeSource source,  bool interactive)?  $default,) {final _that = this;
switch (_that) {
case _CommandParams() when $default != null:
return $default(_that.values,_that.source,_that.interactive);case _:
  return null;

}
}

}

/// @nodoc


class _CommandParams extends CommandParams {
  const _CommandParams({final  Map<String, Object?> values = const <String, Object?>{}, this.source = ChangeSource.user, this.interactive = false}): _values = values,super._();
  

 final  Map<String, Object?> _values;
@override@JsonKey() Map<String, Object?> get values {
  if (_values is EqualUnmodifiableMapView) return _values;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_values);
}

@override@JsonKey() final  ChangeSource source;
@override@JsonKey() final  bool interactive;

/// Create a copy of CommandParams
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CommandParamsCopyWith<_CommandParams> get copyWith => __$CommandParamsCopyWithImpl<_CommandParams>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _CommandParams&&const DeepCollectionEquality().equals(other._values, _values)&&(identical(other.source, source) || other.source == source)&&(identical(other.interactive, interactive) || other.interactive == interactive));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(_values),source,interactive);



}

/// @nodoc
abstract mixin class _$CommandParamsCopyWith<$Res> implements $CommandParamsCopyWith<$Res> {
  factory _$CommandParamsCopyWith(_CommandParams value, $Res Function(_CommandParams) _then) = __$CommandParamsCopyWithImpl;
@override @useResult
$Res call({
 Map<String, Object?> values, ChangeSource source, bool interactive
});




}
/// @nodoc
class __$CommandParamsCopyWithImpl<$Res>
    implements _$CommandParamsCopyWith<$Res> {
  __$CommandParamsCopyWithImpl(this._self, this._then);

  final _CommandParams _self;
  final $Res Function(_CommandParams) _then;

/// Create a copy of CommandParams
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? values = null,Object? source = null,Object? interactive = null,}) {
  return _then(_CommandParams(
values: null == values ? _self._values : values // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,source: null == source ? _self.source : source // ignore: cast_nullable_to_non_nullable
as ChangeSource,interactive: null == interactive ? _self.interactive : interactive // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
