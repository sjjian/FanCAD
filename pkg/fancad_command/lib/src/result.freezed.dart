// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'result.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$CommandResult {

 String get message;
/// Create a copy of CommandResult
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommandResultCopyWith<CommandResult> get copyWith => _$CommandResultCopyWithImpl<CommandResult>(this as CommandResult, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CommandResult&&(identical(other.message, message) || other.message == message));
}


@override
int get hashCode => Object.hash(runtimeType,message);



}

/// @nodoc
abstract mixin class $CommandResultCopyWith<$Res>  {
  factory $CommandResultCopyWith(CommandResult value, $Res Function(CommandResult) _then) = _$CommandResultCopyWithImpl;
@useResult
$Res call({
 String message
});




}
/// @nodoc
class _$CommandResultCopyWithImpl<$Res>
    implements $CommandResultCopyWith<$Res> {
  _$CommandResultCopyWithImpl(this._self, this._then);

  final CommandResult _self;
  final $Res Function(CommandResult) _then;

/// Create a copy of CommandResult
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? message = null,}) {
  return _then(_self.copyWith(
message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [CommandResult].
extension CommandResultPatterns on CommandResult {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( CommandResultGeneric value)?  $default,{TResult Function( CommandResultOk value)?  ok,TResult Function( CommandResultCancelled value)?  cancelled,TResult Function( CommandResultFailed value)?  failed,required TResult orElse(),}){
final _that = this;
switch (_that) {
case CommandResultGeneric() when $default != null:
return $default(_that);case CommandResultOk() when ok != null:
return ok(_that);case CommandResultCancelled() when cancelled != null:
return cancelled(_that);case CommandResultFailed() when failed != null:
return failed(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( CommandResultGeneric value)  $default,{required TResult Function( CommandResultOk value)  ok,required TResult Function( CommandResultCancelled value)  cancelled,required TResult Function( CommandResultFailed value)  failed,}){
final _that = this;
switch (_that) {
case CommandResultGeneric():
return $default(_that);case CommandResultOk():
return ok(_that);case CommandResultCancelled():
return cancelled(_that);case CommandResultFailed():
return failed(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( CommandResultGeneric value)?  $default,{TResult? Function( CommandResultOk value)?  ok,TResult? Function( CommandResultCancelled value)?  cancelled,TResult? Function( CommandResultFailed value)?  failed,}){
final _that = this;
switch (_that) {
case CommandResultGeneric() when $default != null:
return $default(_that);case CommandResultOk() when ok != null:
return ok(_that);case CommandResultCancelled() when cancelled != null:
return cancelled(_that);case CommandResultFailed() when failed != null:
return failed(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( CommandStatus status,  String message,  Map<String, Object?>? data,  List<String> notes,  CommittedTransaction? transaction)?  $default,{TResult Function( String message,  Map<String, Object?>? data,  List<String> notes,  CommittedTransaction? transaction)?  ok,TResult Function( String message)?  cancelled,TResult Function( String message)?  failed,required TResult orElse(),}) {final _that = this;
switch (_that) {
case CommandResultGeneric() when $default != null:
return $default(_that.status,_that.message,_that.data,_that.notes,_that.transaction);case CommandResultOk() when ok != null:
return ok(_that.message,_that.data,_that.notes,_that.transaction);case CommandResultCancelled() when cancelled != null:
return cancelled(_that.message);case CommandResultFailed() when failed != null:
return failed(_that.message);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( CommandStatus status,  String message,  Map<String, Object?>? data,  List<String> notes,  CommittedTransaction? transaction)  $default,{required TResult Function( String message,  Map<String, Object?>? data,  List<String> notes,  CommittedTransaction? transaction)  ok,required TResult Function( String message)  cancelled,required TResult Function( String message)  failed,}) {final _that = this;
switch (_that) {
case CommandResultGeneric():
return $default(_that.status,_that.message,_that.data,_that.notes,_that.transaction);case CommandResultOk():
return ok(_that.message,_that.data,_that.notes,_that.transaction);case CommandResultCancelled():
return cancelled(_that.message);case CommandResultFailed():
return failed(_that.message);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( CommandStatus status,  String message,  Map<String, Object?>? data,  List<String> notes,  CommittedTransaction? transaction)?  $default,{TResult? Function( String message,  Map<String, Object?>? data,  List<String> notes,  CommittedTransaction? transaction)?  ok,TResult? Function( String message)?  cancelled,TResult? Function( String message)?  failed,}) {final _that = this;
switch (_that) {
case CommandResultGeneric() when $default != null:
return $default(_that.status,_that.message,_that.data,_that.notes,_that.transaction);case CommandResultOk() when ok != null:
return ok(_that.message,_that.data,_that.notes,_that.transaction);case CommandResultCancelled() when cancelled != null:
return cancelled(_that.message);case CommandResultFailed() when failed != null:
return failed(_that.message);case _:
  return null;

}
}

}

/// @nodoc


class CommandResultGeneric extends CommandResult {
  const CommandResultGeneric({required this.status, this.message = '', final  Map<String, Object?>? data, final  List<String> notes = const <String>[], this.transaction}): _data = data,_notes = notes,super._();
  

 final  CommandStatus status;
@override@JsonKey() final  String message;
 final  Map<String, Object?>? _data;
 Map<String, Object?>? get data {
  final value = _data;
  if (value == null) return null;
  if (_data is EqualUnmodifiableMapView) return _data;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}

 final  List<String> _notes;
@JsonKey() List<String> get notes {
  if (_notes is EqualUnmodifiableListView) return _notes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_notes);
}

 final  CommittedTransaction? transaction;

/// Create a copy of CommandResult
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommandResultGenericCopyWith<CommandResultGeneric> get copyWith => _$CommandResultGenericCopyWithImpl<CommandResultGeneric>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CommandResultGeneric&&(identical(other.status, status) || other.status == status)&&(identical(other.message, message) || other.message == message)&&const DeepCollectionEquality().equals(other._data, _data)&&const DeepCollectionEquality().equals(other._notes, _notes)&&(identical(other.transaction, transaction) || other.transaction == transaction));
}


@override
int get hashCode => Object.hash(runtimeType,status,message,const DeepCollectionEquality().hash(_data),const DeepCollectionEquality().hash(_notes),transaction);



}

/// @nodoc
abstract mixin class $CommandResultGenericCopyWith<$Res> implements $CommandResultCopyWith<$Res> {
  factory $CommandResultGenericCopyWith(CommandResultGeneric value, $Res Function(CommandResultGeneric) _then) = _$CommandResultGenericCopyWithImpl;
@override @useResult
$Res call({
 CommandStatus status, String message, Map<String, Object?>? data, List<String> notes, CommittedTransaction? transaction
});




}
/// @nodoc
class _$CommandResultGenericCopyWithImpl<$Res>
    implements $CommandResultGenericCopyWith<$Res> {
  _$CommandResultGenericCopyWithImpl(this._self, this._then);

  final CommandResultGeneric _self;
  final $Res Function(CommandResultGeneric) _then;

/// Create a copy of CommandResult
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? status = null,Object? message = null,Object? data = freezed,Object? notes = null,Object? transaction = freezed,}) {
  return _then(CommandResultGeneric(
status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as CommandStatus,message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,data: freezed == data ? _self._data : data // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>?,notes: null == notes ? _self._notes : notes // ignore: cast_nullable_to_non_nullable
as List<String>,transaction: freezed == transaction ? _self.transaction : transaction // ignore: cast_nullable_to_non_nullable
as CommittedTransaction?,
  ));
}


}

/// @nodoc


class CommandResultOk extends CommandResult {
  const CommandResultOk({this.message = '', final  Map<String, Object?>? data, final  List<String> notes = const <String>[], this.transaction}): _data = data,_notes = notes,super._();
  

@override@JsonKey() final  String message;
 final  Map<String, Object?>? _data;
 Map<String, Object?>? get data {
  final value = _data;
  if (value == null) return null;
  if (_data is EqualUnmodifiableMapView) return _data;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}

 final  List<String> _notes;
@JsonKey() List<String> get notes {
  if (_notes is EqualUnmodifiableListView) return _notes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_notes);
}

 final  CommittedTransaction? transaction;

/// Create a copy of CommandResult
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommandResultOkCopyWith<CommandResultOk> get copyWith => _$CommandResultOkCopyWithImpl<CommandResultOk>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CommandResultOk&&(identical(other.message, message) || other.message == message)&&const DeepCollectionEquality().equals(other._data, _data)&&const DeepCollectionEquality().equals(other._notes, _notes)&&(identical(other.transaction, transaction) || other.transaction == transaction));
}


@override
int get hashCode => Object.hash(runtimeType,message,const DeepCollectionEquality().hash(_data),const DeepCollectionEquality().hash(_notes),transaction);



}

/// @nodoc
abstract mixin class $CommandResultOkCopyWith<$Res> implements $CommandResultCopyWith<$Res> {
  factory $CommandResultOkCopyWith(CommandResultOk value, $Res Function(CommandResultOk) _then) = _$CommandResultOkCopyWithImpl;
@override @useResult
$Res call({
 String message, Map<String, Object?>? data, List<String> notes, CommittedTransaction? transaction
});




}
/// @nodoc
class _$CommandResultOkCopyWithImpl<$Res>
    implements $CommandResultOkCopyWith<$Res> {
  _$CommandResultOkCopyWithImpl(this._self, this._then);

  final CommandResultOk _self;
  final $Res Function(CommandResultOk) _then;

/// Create a copy of CommandResult
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? message = null,Object? data = freezed,Object? notes = null,Object? transaction = freezed,}) {
  return _then(CommandResultOk(
message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,data: freezed == data ? _self._data : data // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>?,notes: null == notes ? _self._notes : notes // ignore: cast_nullable_to_non_nullable
as List<String>,transaction: freezed == transaction ? _self.transaction : transaction // ignore: cast_nullable_to_non_nullable
as CommittedTransaction?,
  ));
}


}

/// @nodoc


class CommandResultCancelled extends CommandResult {
  const CommandResultCancelled([this.message = 'Cancelled']): super._();
  

@override@JsonKey() final  String message;

/// Create a copy of CommandResult
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommandResultCancelledCopyWith<CommandResultCancelled> get copyWith => _$CommandResultCancelledCopyWithImpl<CommandResultCancelled>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CommandResultCancelled&&(identical(other.message, message) || other.message == message));
}


@override
int get hashCode => Object.hash(runtimeType,message);



}

/// @nodoc
abstract mixin class $CommandResultCancelledCopyWith<$Res> implements $CommandResultCopyWith<$Res> {
  factory $CommandResultCancelledCopyWith(CommandResultCancelled value, $Res Function(CommandResultCancelled) _then) = _$CommandResultCancelledCopyWithImpl;
@override @useResult
$Res call({
 String message
});




}
/// @nodoc
class _$CommandResultCancelledCopyWithImpl<$Res>
    implements $CommandResultCancelledCopyWith<$Res> {
  _$CommandResultCancelledCopyWithImpl(this._self, this._then);

  final CommandResultCancelled _self;
  final $Res Function(CommandResultCancelled) _then;

/// Create a copy of CommandResult
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? message = null,}) {
  return _then(CommandResultCancelled(
null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class CommandResultFailed extends CommandResult {
  const CommandResultFailed(this.message): super._();
  

@override final  String message;

/// Create a copy of CommandResult
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommandResultFailedCopyWith<CommandResultFailed> get copyWith => _$CommandResultFailedCopyWithImpl<CommandResultFailed>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CommandResultFailed&&(identical(other.message, message) || other.message == message));
}


@override
int get hashCode => Object.hash(runtimeType,message);



}

/// @nodoc
abstract mixin class $CommandResultFailedCopyWith<$Res> implements $CommandResultCopyWith<$Res> {
  factory $CommandResultFailedCopyWith(CommandResultFailed value, $Res Function(CommandResultFailed) _then) = _$CommandResultFailedCopyWithImpl;
@override @useResult
$Res call({
 String message
});




}
/// @nodoc
class _$CommandResultFailedCopyWithImpl<$Res>
    implements $CommandResultFailedCopyWith<$Res> {
  _$CommandResultFailedCopyWithImpl(this._self, this._then);

  final CommandResultFailed _self;
  final $Res Function(CommandResultFailed) _then;

/// Create a copy of CommandResult
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? message = null,}) {
  return _then(CommandResultFailed(
null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
