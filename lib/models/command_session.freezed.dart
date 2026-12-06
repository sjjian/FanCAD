// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'command_session.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$CommandSessionModel {

 CommandSessionPhase get phase; String? get commandId; CommandParams? get values; InputDecl? get current; CommandResult? get result;
/// Create a copy of CommandSessionModel
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommandSessionModelCopyWith<CommandSessionModel> get copyWith => _$CommandSessionModelCopyWithImpl<CommandSessionModel>(this as CommandSessionModel, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CommandSessionModel&&(identical(other.phase, phase) || other.phase == phase)&&(identical(other.commandId, commandId) || other.commandId == commandId)&&(identical(other.values, values) || other.values == values)&&(identical(other.current, current) || other.current == current)&&(identical(other.result, result) || other.result == result));
}


@override
int get hashCode => Object.hash(runtimeType,phase,commandId,values,current,result);

@override
String toString() {
  return 'CommandSessionModel(phase: $phase, commandId: $commandId, values: $values, current: $current, result: $result)';
}


}

/// @nodoc
abstract mixin class $CommandSessionModelCopyWith<$Res>  {
  factory $CommandSessionModelCopyWith(CommandSessionModel value, $Res Function(CommandSessionModel) _then) = _$CommandSessionModelCopyWithImpl;
@useResult
$Res call({
 CommandSessionPhase phase, String? commandId, CommandParams? values, InputDecl? current, CommandResult? result
});




}
/// @nodoc
class _$CommandSessionModelCopyWithImpl<$Res>
    implements $CommandSessionModelCopyWith<$Res> {
  _$CommandSessionModelCopyWithImpl(this._self, this._then);

  final CommandSessionModel _self;
  final $Res Function(CommandSessionModel) _then;

/// Create a copy of CommandSessionModel
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? phase = null,Object? commandId = freezed,Object? values = freezed,Object? current = freezed,Object? result = freezed,}) {
  return _then(_self.copyWith(
phase: null == phase ? _self.phase : phase // ignore: cast_nullable_to_non_nullable
as CommandSessionPhase,commandId: freezed == commandId ? _self.commandId : commandId // ignore: cast_nullable_to_non_nullable
as String?,values: freezed == values ? _self.values : values // ignore: cast_nullable_to_non_nullable
as CommandParams?,current: freezed == current ? _self.current : current // ignore: cast_nullable_to_non_nullable
as InputDecl?,result: freezed == result ? _self.result : result // ignore: cast_nullable_to_non_nullable
as CommandResult?,
  ));
}

}


/// Adds pattern-matching-related methods to [CommandSessionModel].
extension CommandSessionModelPatterns on CommandSessionModel {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CommandSessionModel value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CommandSessionModel() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CommandSessionModel value)  $default,){
final _that = this;
switch (_that) {
case _CommandSessionModel():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CommandSessionModel value)?  $default,){
final _that = this;
switch (_that) {
case _CommandSessionModel() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( CommandSessionPhase phase,  String? commandId,  CommandParams? values,  InputDecl? current,  CommandResult? result)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CommandSessionModel() when $default != null:
return $default(_that.phase,_that.commandId,_that.values,_that.current,_that.result);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( CommandSessionPhase phase,  String? commandId,  CommandParams? values,  InputDecl? current,  CommandResult? result)  $default,) {final _that = this;
switch (_that) {
case _CommandSessionModel():
return $default(_that.phase,_that.commandId,_that.values,_that.current,_that.result);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( CommandSessionPhase phase,  String? commandId,  CommandParams? values,  InputDecl? current,  CommandResult? result)?  $default,) {final _that = this;
switch (_that) {
case _CommandSessionModel() when $default != null:
return $default(_that.phase,_that.commandId,_that.values,_that.current,_that.result);case _:
  return null;

}
}

}

/// @nodoc


class _CommandSessionModel implements CommandSessionModel {
  const _CommandSessionModel({this.phase = CommandSessionPhase.idle, this.commandId, this.values, this.current, this.result});
  

@override@JsonKey() final  CommandSessionPhase phase;
@override final  String? commandId;
@override final  CommandParams? values;
@override final  InputDecl? current;
@override final  CommandResult? result;

/// Create a copy of CommandSessionModel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CommandSessionModelCopyWith<_CommandSessionModel> get copyWith => __$CommandSessionModelCopyWithImpl<_CommandSessionModel>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _CommandSessionModel&&(identical(other.phase, phase) || other.phase == phase)&&(identical(other.commandId, commandId) || other.commandId == commandId)&&(identical(other.values, values) || other.values == values)&&(identical(other.current, current) || other.current == current)&&(identical(other.result, result) || other.result == result));
}


@override
int get hashCode => Object.hash(runtimeType,phase,commandId,values,current,result);

@override
String toString() {
  return 'CommandSessionModel(phase: $phase, commandId: $commandId, values: $values, current: $current, result: $result)';
}


}

/// @nodoc
abstract mixin class _$CommandSessionModelCopyWith<$Res> implements $CommandSessionModelCopyWith<$Res> {
  factory _$CommandSessionModelCopyWith(_CommandSessionModel value, $Res Function(_CommandSessionModel) _then) = __$CommandSessionModelCopyWithImpl;
@override @useResult
$Res call({
 CommandSessionPhase phase, String? commandId, CommandParams? values, InputDecl? current, CommandResult? result
});




}
/// @nodoc
class __$CommandSessionModelCopyWithImpl<$Res>
    implements _$CommandSessionModelCopyWith<$Res> {
  __$CommandSessionModelCopyWithImpl(this._self, this._then);

  final _CommandSessionModel _self;
  final $Res Function(_CommandSessionModel) _then;

/// Create a copy of CommandSessionModel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? phase = null,Object? commandId = freezed,Object? values = freezed,Object? current = freezed,Object? result = freezed,}) {
  return _then(_CommandSessionModel(
phase: null == phase ? _self.phase : phase // ignore: cast_nullable_to_non_nullable
as CommandSessionPhase,commandId: freezed == commandId ? _self.commandId : commandId // ignore: cast_nullable_to_non_nullable
as String?,values: freezed == values ? _self.values : values // ignore: cast_nullable_to_non_nullable
as CommandParams?,current: freezed == current ? _self.current : current // ignore: cast_nullable_to_non_nullable
as InputDecl?,result: freezed == result ? _self.result : result // ignore: cast_nullable_to_non_nullable
as CommandResult?,
  ));
}


}

// dart format on
