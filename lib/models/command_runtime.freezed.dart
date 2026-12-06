// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'command_runtime.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$CommandRuntimeModel {

 Map<String, String> get runningCommands; Map<String, String> get lastCommands;
/// Create a copy of CommandRuntimeModel
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommandRuntimeModelCopyWith<CommandRuntimeModel> get copyWith => _$CommandRuntimeModelCopyWithImpl<CommandRuntimeModel>(this as CommandRuntimeModel, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CommandRuntimeModel&&const DeepCollectionEquality().equals(other.runningCommands, runningCommands)&&const DeepCollectionEquality().equals(other.lastCommands, lastCommands));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(runningCommands),const DeepCollectionEquality().hash(lastCommands));

@override
String toString() {
  return 'CommandRuntimeModel(runningCommands: $runningCommands, lastCommands: $lastCommands)';
}


}

/// @nodoc
abstract mixin class $CommandRuntimeModelCopyWith<$Res>  {
  factory $CommandRuntimeModelCopyWith(CommandRuntimeModel value, $Res Function(CommandRuntimeModel) _then) = _$CommandRuntimeModelCopyWithImpl;
@useResult
$Res call({
 Map<String, String> runningCommands, Map<String, String> lastCommands
});




}
/// @nodoc
class _$CommandRuntimeModelCopyWithImpl<$Res>
    implements $CommandRuntimeModelCopyWith<$Res> {
  _$CommandRuntimeModelCopyWithImpl(this._self, this._then);

  final CommandRuntimeModel _self;
  final $Res Function(CommandRuntimeModel) _then;

/// Create a copy of CommandRuntimeModel
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? runningCommands = null,Object? lastCommands = null,}) {
  return _then(_self.copyWith(
runningCommands: null == runningCommands ? _self.runningCommands : runningCommands // ignore: cast_nullable_to_non_nullable
as Map<String, String>,lastCommands: null == lastCommands ? _self.lastCommands : lastCommands // ignore: cast_nullable_to_non_nullable
as Map<String, String>,
  ));
}

}


/// Adds pattern-matching-related methods to [CommandRuntimeModel].
extension CommandRuntimeModelPatterns on CommandRuntimeModel {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CommandRuntimeModel value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CommandRuntimeModel() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CommandRuntimeModel value)  $default,){
final _that = this;
switch (_that) {
case _CommandRuntimeModel():
return $default(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CommandRuntimeModel value)?  $default,){
final _that = this;
switch (_that) {
case _CommandRuntimeModel() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( Map<String, String> runningCommands,  Map<String, String> lastCommands)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CommandRuntimeModel() when $default != null:
return $default(_that.runningCommands,_that.lastCommands);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( Map<String, String> runningCommands,  Map<String, String> lastCommands)  $default,) {final _that = this;
switch (_that) {
case _CommandRuntimeModel():
return $default(_that.runningCommands,_that.lastCommands);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( Map<String, String> runningCommands,  Map<String, String> lastCommands)?  $default,) {final _that = this;
switch (_that) {
case _CommandRuntimeModel() when $default != null:
return $default(_that.runningCommands,_that.lastCommands);case _:
  return null;

}
}

}

/// @nodoc


class _CommandRuntimeModel implements CommandRuntimeModel {
  const _CommandRuntimeModel({final  Map<String, String> runningCommands = const <String, String>{}, final  Map<String, String> lastCommands = const <String, String>{}}): _runningCommands = runningCommands,_lastCommands = lastCommands;
  

 final  Map<String, String> _runningCommands;
@override@JsonKey() Map<String, String> get runningCommands {
  if (_runningCommands is EqualUnmodifiableMapView) return _runningCommands;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_runningCommands);
}

 final  Map<String, String> _lastCommands;
@override@JsonKey() Map<String, String> get lastCommands {
  if (_lastCommands is EqualUnmodifiableMapView) return _lastCommands;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_lastCommands);
}


/// Create a copy of CommandRuntimeModel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CommandRuntimeModelCopyWith<_CommandRuntimeModel> get copyWith => __$CommandRuntimeModelCopyWithImpl<_CommandRuntimeModel>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _CommandRuntimeModel&&const DeepCollectionEquality().equals(other._runningCommands, _runningCommands)&&const DeepCollectionEquality().equals(other._lastCommands, _lastCommands));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(_runningCommands),const DeepCollectionEquality().hash(_lastCommands));

@override
String toString() {
  return 'CommandRuntimeModel(runningCommands: $runningCommands, lastCommands: $lastCommands)';
}


}

/// @nodoc
abstract mixin class _$CommandRuntimeModelCopyWith<$Res> implements $CommandRuntimeModelCopyWith<$Res> {
  factory _$CommandRuntimeModelCopyWith(_CommandRuntimeModel value, $Res Function(_CommandRuntimeModel) _then) = __$CommandRuntimeModelCopyWithImpl;
@override @useResult
$Res call({
 Map<String, String> runningCommands, Map<String, String> lastCommands
});




}
/// @nodoc
class __$CommandRuntimeModelCopyWithImpl<$Res>
    implements _$CommandRuntimeModelCopyWith<$Res> {
  __$CommandRuntimeModelCopyWithImpl(this._self, this._then);

  final _CommandRuntimeModel _self;
  final $Res Function(_CommandRuntimeModel) _then;

/// Create a copy of CommandRuntimeModel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? runningCommands = null,Object? lastCommands = null,}) {
  return _then(_CommandRuntimeModel(
runningCommands: null == runningCommands ? _self._runningCommands : runningCommands // ignore: cast_nullable_to_non_nullable
as Map<String, String>,lastCommands: null == lastCommands ? _self._lastCommands : lastCommands // ignore: cast_nullable_to_non_nullable
as Map<String, String>,
  ));
}


}

// dart format on
