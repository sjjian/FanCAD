// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'command_interaction.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$InteractionHeader {

 String get tabId; String get commandId; InputDecl get step; CommandRun get values; String get prompt; List<String> get options; String? get error;
/// Create a copy of InteractionHeader
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$InteractionHeaderCopyWith<InteractionHeader> get copyWith => _$InteractionHeaderCopyWithImpl<InteractionHeader>(this as InteractionHeader, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is InteractionHeader&&(identical(other.tabId, tabId) || other.tabId == tabId)&&(identical(other.commandId, commandId) || other.commandId == commandId)&&(identical(other.step, step) || other.step == step)&&(identical(other.values, values) || other.values == values)&&(identical(other.prompt, prompt) || other.prompt == prompt)&&const DeepCollectionEquality().equals(other.options, options)&&(identical(other.error, error) || other.error == error));
}


@override
int get hashCode => Object.hash(runtimeType,tabId,commandId,step,values,prompt,const DeepCollectionEquality().hash(options),error);

@override
String toString() {
  return 'InteractionHeader(tabId: $tabId, commandId: $commandId, step: $step, values: $values, prompt: $prompt, options: $options, error: $error)';
}


}

/// @nodoc
abstract mixin class $InteractionHeaderCopyWith<$Res>  {
  factory $InteractionHeaderCopyWith(InteractionHeader value, $Res Function(InteractionHeader) _then) = _$InteractionHeaderCopyWithImpl;
@useResult
$Res call({
 String tabId, String commandId, InputDecl step, CommandRun values, String prompt, List<String> options, String? error
});




}
/// @nodoc
class _$InteractionHeaderCopyWithImpl<$Res>
    implements $InteractionHeaderCopyWith<$Res> {
  _$InteractionHeaderCopyWithImpl(this._self, this._then);

  final InteractionHeader _self;
  final $Res Function(InteractionHeader) _then;

/// Create a copy of InteractionHeader
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? tabId = null,Object? commandId = null,Object? step = null,Object? values = null,Object? prompt = null,Object? options = null,Object? error = freezed,}) {
  return _then(_self.copyWith(
tabId: null == tabId ? _self.tabId : tabId // ignore: cast_nullable_to_non_nullable
as String,commandId: null == commandId ? _self.commandId : commandId // ignore: cast_nullable_to_non_nullable
as String,step: null == step ? _self.step : step // ignore: cast_nullable_to_non_nullable
as InputDecl,values: null == values ? _self.values : values // ignore: cast_nullable_to_non_nullable
as CommandRun,prompt: null == prompt ? _self.prompt : prompt // ignore: cast_nullable_to_non_nullable
as String,options: null == options ? _self.options : options // ignore: cast_nullable_to_non_nullable
as List<String>,error: freezed == error ? _self.error : error // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [InteractionHeader].
extension InteractionHeaderPatterns on InteractionHeader {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _InteractionHeader value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _InteractionHeader() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _InteractionHeader value)  $default,){
final _that = this;
switch (_that) {
case _InteractionHeader():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _InteractionHeader value)?  $default,){
final _that = this;
switch (_that) {
case _InteractionHeader() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String tabId,  String commandId,  InputDecl step,  CommandRun values,  String prompt,  List<String> options,  String? error)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _InteractionHeader() when $default != null:
return $default(_that.tabId,_that.commandId,_that.step,_that.values,_that.prompt,_that.options,_that.error);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String tabId,  String commandId,  InputDecl step,  CommandRun values,  String prompt,  List<String> options,  String? error)  $default,) {final _that = this;
switch (_that) {
case _InteractionHeader():
return $default(_that.tabId,_that.commandId,_that.step,_that.values,_that.prompt,_that.options,_that.error);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String tabId,  String commandId,  InputDecl step,  CommandRun values,  String prompt,  List<String> options,  String? error)?  $default,) {final _that = this;
switch (_that) {
case _InteractionHeader() when $default != null:
return $default(_that.tabId,_that.commandId,_that.step,_that.values,_that.prompt,_that.options,_that.error);case _:
  return null;

}
}

}

/// @nodoc


class _InteractionHeader implements InteractionHeader {
  const _InteractionHeader({required this.tabId, required this.commandId, required this.step, required this.values, required this.prompt, final  List<String> options = const [], this.error}): _options = options;
  

@override final  String tabId;
@override final  String commandId;
@override final  InputDecl step;
@override final  CommandRun values;
@override final  String prompt;
 final  List<String> _options;
@override@JsonKey() List<String> get options {
  if (_options is EqualUnmodifiableListView) return _options;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_options);
}

@override final  String? error;

/// Create a copy of InteractionHeader
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$InteractionHeaderCopyWith<_InteractionHeader> get copyWith => __$InteractionHeaderCopyWithImpl<_InteractionHeader>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _InteractionHeader&&(identical(other.tabId, tabId) || other.tabId == tabId)&&(identical(other.commandId, commandId) || other.commandId == commandId)&&(identical(other.step, step) || other.step == step)&&(identical(other.values, values) || other.values == values)&&(identical(other.prompt, prompt) || other.prompt == prompt)&&const DeepCollectionEquality().equals(other._options, _options)&&(identical(other.error, error) || other.error == error));
}


@override
int get hashCode => Object.hash(runtimeType,tabId,commandId,step,values,prompt,const DeepCollectionEquality().hash(_options),error);

@override
String toString() {
  return 'InteractionHeader(tabId: $tabId, commandId: $commandId, step: $step, values: $values, prompt: $prompt, options: $options, error: $error)';
}


}

/// @nodoc
abstract mixin class _$InteractionHeaderCopyWith<$Res> implements $InteractionHeaderCopyWith<$Res> {
  factory _$InteractionHeaderCopyWith(_InteractionHeader value, $Res Function(_InteractionHeader) _then) = __$InteractionHeaderCopyWithImpl;
@override @useResult
$Res call({
 String tabId, String commandId, InputDecl step, CommandRun values, String prompt, List<String> options, String? error
});




}
/// @nodoc
class __$InteractionHeaderCopyWithImpl<$Res>
    implements _$InteractionHeaderCopyWith<$Res> {
  __$InteractionHeaderCopyWithImpl(this._self, this._then);

  final _InteractionHeader _self;
  final $Res Function(_InteractionHeader) _then;

/// Create a copy of InteractionHeader
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? tabId = null,Object? commandId = null,Object? step = null,Object? values = null,Object? prompt = null,Object? options = null,Object? error = freezed,}) {
  return _then(_InteractionHeader(
tabId: null == tabId ? _self.tabId : tabId // ignore: cast_nullable_to_non_nullable
as String,commandId: null == commandId ? _self.commandId : commandId // ignore: cast_nullable_to_non_nullable
as String,step: null == step ? _self.step : step // ignore: cast_nullable_to_non_nullable
as InputDecl,values: null == values ? _self.values : values // ignore: cast_nullable_to_non_nullable
as CommandRun,prompt: null == prompt ? _self.prompt : prompt // ignore: cast_nullable_to_non_nullable
as String,options: null == options ? _self._options : options // ignore: cast_nullable_to_non_nullable
as List<String>,error: freezed == error ? _self.error : error // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc
mixin _$InteractionModel {

 InteractionHeader get header;
/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$InteractionModelCopyWith<InteractionModel> get copyWith => _$InteractionModelCopyWithImpl<InteractionModel>(this as InteractionModel, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is InteractionModel&&(identical(other.header, header) || other.header == header));
}


@override
int get hashCode => Object.hash(runtimeType,header);

@override
String toString() {
  return 'InteractionModel(header: $header)';
}


}

/// @nodoc
abstract mixin class $InteractionModelCopyWith<$Res>  {
  factory $InteractionModelCopyWith(InteractionModel value, $Res Function(InteractionModel) _then) = _$InteractionModelCopyWithImpl;
@useResult
$Res call({
 InteractionHeader header
});


$InteractionHeaderCopyWith<$Res> get header;

}
/// @nodoc
class _$InteractionModelCopyWithImpl<$Res>
    implements $InteractionModelCopyWith<$Res> {
  _$InteractionModelCopyWithImpl(this._self, this._then);

  final InteractionModel _self;
  final $Res Function(InteractionModel) _then;

/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? header = null,}) {
  return _then(_self.copyWith(
header: null == header ? _self.header : header // ignore: cast_nullable_to_non_nullable
as InteractionHeader,
  ));
}
/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$InteractionHeaderCopyWith<$Res> get header {
  
  return $InteractionHeaderCopyWith<$Res>(_self.header, (value) {
    return _then(_self.copyWith(header: value));
  });
}
}


/// Adds pattern-matching-related methods to [InteractionModel].
extension InteractionModelPatterns on InteractionModel {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( TextInteractionModel value)?  text,TResult Function( NumberInteractionModel value)?  number,TResult Function( IntegerInteractionModel value)?  integer,TResult Function( KeywordInteractionModel value)?  keyword,TResult Function( ConfirmInteractionModel value)?  confirm,TResult Function( PointInteractionModel value)?  point,TResult Function( DistanceInteractionModel value)?  distance,TResult Function( AngleInteractionModel value)?  angle,TResult Function( SelectionInteractionModel value)?  selection,TResult Function( WindowInteractionModel value)?  window,TResult Function( PointRunInteractionModel value)?  pointRun,required TResult orElse(),}){
final _that = this;
switch (_that) {
case TextInteractionModel() when text != null:
return text(_that);case NumberInteractionModel() when number != null:
return number(_that);case IntegerInteractionModel() when integer != null:
return integer(_that);case KeywordInteractionModel() when keyword != null:
return keyword(_that);case ConfirmInteractionModel() when confirm != null:
return confirm(_that);case PointInteractionModel() when point != null:
return point(_that);case DistanceInteractionModel() when distance != null:
return distance(_that);case AngleInteractionModel() when angle != null:
return angle(_that);case SelectionInteractionModel() when selection != null:
return selection(_that);case WindowInteractionModel() when window != null:
return window(_that);case PointRunInteractionModel() when pointRun != null:
return pointRun(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( TextInteractionModel value)  text,required TResult Function( NumberInteractionModel value)  number,required TResult Function( IntegerInteractionModel value)  integer,required TResult Function( KeywordInteractionModel value)  keyword,required TResult Function( ConfirmInteractionModel value)  confirm,required TResult Function( PointInteractionModel value)  point,required TResult Function( DistanceInteractionModel value)  distance,required TResult Function( AngleInteractionModel value)  angle,required TResult Function( SelectionInteractionModel value)  selection,required TResult Function( WindowInteractionModel value)  window,required TResult Function( PointRunInteractionModel value)  pointRun,}){
final _that = this;
switch (_that) {
case TextInteractionModel():
return text(_that);case NumberInteractionModel():
return number(_that);case IntegerInteractionModel():
return integer(_that);case KeywordInteractionModel():
return keyword(_that);case ConfirmInteractionModel():
return confirm(_that);case PointInteractionModel():
return point(_that);case DistanceInteractionModel():
return distance(_that);case AngleInteractionModel():
return angle(_that);case SelectionInteractionModel():
return selection(_that);case WindowInteractionModel():
return window(_that);case PointRunInteractionModel():
return pointRun(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( TextInteractionModel value)?  text,TResult? Function( NumberInteractionModel value)?  number,TResult? Function( IntegerInteractionModel value)?  integer,TResult? Function( KeywordInteractionModel value)?  keyword,TResult? Function( ConfirmInteractionModel value)?  confirm,TResult? Function( PointInteractionModel value)?  point,TResult? Function( DistanceInteractionModel value)?  distance,TResult? Function( AngleInteractionModel value)?  angle,TResult? Function( SelectionInteractionModel value)?  selection,TResult? Function( WindowInteractionModel value)?  window,TResult? Function( PointRunInteractionModel value)?  pointRun,}){
final _that = this;
switch (_that) {
case TextInteractionModel() when text != null:
return text(_that);case NumberInteractionModel() when number != null:
return number(_that);case IntegerInteractionModel() when integer != null:
return integer(_that);case KeywordInteractionModel() when keyword != null:
return keyword(_that);case ConfirmInteractionModel() when confirm != null:
return confirm(_that);case PointInteractionModel() when point != null:
return point(_that);case DistanceInteractionModel() when distance != null:
return distance(_that);case AngleInteractionModel() when angle != null:
return angle(_that);case SelectionInteractionModel() when selection != null:
return selection(_that);case WindowInteractionModel() when window != null:
return window(_that);case PointRunInteractionModel() when pointRun != null:
return pointRun(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( InteractionHeader header,  String text,  String? defaultValue,  InputCandidates? candidates,  bool canAccept)?  text,TResult Function( InteractionHeader header,  String text,  double? defaultValue,  bool canAccept)?  number,TResult Function( InteractionHeader header,  String text,  int? defaultValue,  bool canAccept)?  integer,TResult Function( InteractionHeader header,  String text,  String? defaultValue,  bool canAccept)?  keyword,TResult Function( InteractionHeader header,  String text,  bool? defaultValue,  bool canAccept)?  confirm,TResult Function( InteractionHeader header,  Vec2? anchor,  Vec2? lastPick,  List<Vec2> markers,  bool finishable)?  point,TResult Function( InteractionHeader header,  Vec2? anchor,  Vec2? lastPick,  List<Vec2> markers)?  distance,TResult Function( InteractionHeader header,  Vec2? anchor,  Vec2? lastPick,  List<Vec2> markers)?  angle,TResult Function( InteractionHeader header,  int count,  int minCount,  bool canAccept,  bool single,  List<int> ids)?  selection,TResult Function( InteractionHeader header,  Vec2? first)?  window,TResult Function( InteractionHeader header,  List<Vec2> points,  bool closed,  bool canClose,  bool canFinish,  bool closeable,  String undoLabel,  String closeLabel,  String finishLabel)?  pointRun,required TResult orElse(),}) {final _that = this;
switch (_that) {
case TextInteractionModel() when text != null:
return text(_that.header,_that.text,_that.defaultValue,_that.candidates,_that.canAccept);case NumberInteractionModel() when number != null:
return number(_that.header,_that.text,_that.defaultValue,_that.canAccept);case IntegerInteractionModel() when integer != null:
return integer(_that.header,_that.text,_that.defaultValue,_that.canAccept);case KeywordInteractionModel() when keyword != null:
return keyword(_that.header,_that.text,_that.defaultValue,_that.canAccept);case ConfirmInteractionModel() when confirm != null:
return confirm(_that.header,_that.text,_that.defaultValue,_that.canAccept);case PointInteractionModel() when point != null:
return point(_that.header,_that.anchor,_that.lastPick,_that.markers,_that.finishable);case DistanceInteractionModel() when distance != null:
return distance(_that.header,_that.anchor,_that.lastPick,_that.markers);case AngleInteractionModel() when angle != null:
return angle(_that.header,_that.anchor,_that.lastPick,_that.markers);case SelectionInteractionModel() when selection != null:
return selection(_that.header,_that.count,_that.minCount,_that.canAccept,_that.single,_that.ids);case WindowInteractionModel() when window != null:
return window(_that.header,_that.first);case PointRunInteractionModel() when pointRun != null:
return pointRun(_that.header,_that.points,_that.closed,_that.canClose,_that.canFinish,_that.closeable,_that.undoLabel,_that.closeLabel,_that.finishLabel);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( InteractionHeader header,  String text,  String? defaultValue,  InputCandidates? candidates,  bool canAccept)  text,required TResult Function( InteractionHeader header,  String text,  double? defaultValue,  bool canAccept)  number,required TResult Function( InteractionHeader header,  String text,  int? defaultValue,  bool canAccept)  integer,required TResult Function( InteractionHeader header,  String text,  String? defaultValue,  bool canAccept)  keyword,required TResult Function( InteractionHeader header,  String text,  bool? defaultValue,  bool canAccept)  confirm,required TResult Function( InteractionHeader header,  Vec2? anchor,  Vec2? lastPick,  List<Vec2> markers,  bool finishable)  point,required TResult Function( InteractionHeader header,  Vec2? anchor,  Vec2? lastPick,  List<Vec2> markers)  distance,required TResult Function( InteractionHeader header,  Vec2? anchor,  Vec2? lastPick,  List<Vec2> markers)  angle,required TResult Function( InteractionHeader header,  int count,  int minCount,  bool canAccept,  bool single,  List<int> ids)  selection,required TResult Function( InteractionHeader header,  Vec2? first)  window,required TResult Function( InteractionHeader header,  List<Vec2> points,  bool closed,  bool canClose,  bool canFinish,  bool closeable,  String undoLabel,  String closeLabel,  String finishLabel)  pointRun,}) {final _that = this;
switch (_that) {
case TextInteractionModel():
return text(_that.header,_that.text,_that.defaultValue,_that.candidates,_that.canAccept);case NumberInteractionModel():
return number(_that.header,_that.text,_that.defaultValue,_that.canAccept);case IntegerInteractionModel():
return integer(_that.header,_that.text,_that.defaultValue,_that.canAccept);case KeywordInteractionModel():
return keyword(_that.header,_that.text,_that.defaultValue,_that.canAccept);case ConfirmInteractionModel():
return confirm(_that.header,_that.text,_that.defaultValue,_that.canAccept);case PointInteractionModel():
return point(_that.header,_that.anchor,_that.lastPick,_that.markers,_that.finishable);case DistanceInteractionModel():
return distance(_that.header,_that.anchor,_that.lastPick,_that.markers);case AngleInteractionModel():
return angle(_that.header,_that.anchor,_that.lastPick,_that.markers);case SelectionInteractionModel():
return selection(_that.header,_that.count,_that.minCount,_that.canAccept,_that.single,_that.ids);case WindowInteractionModel():
return window(_that.header,_that.first);case PointRunInteractionModel():
return pointRun(_that.header,_that.points,_that.closed,_that.canClose,_that.canFinish,_that.closeable,_that.undoLabel,_that.closeLabel,_that.finishLabel);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( InteractionHeader header,  String text,  String? defaultValue,  InputCandidates? candidates,  bool canAccept)?  text,TResult? Function( InteractionHeader header,  String text,  double? defaultValue,  bool canAccept)?  number,TResult? Function( InteractionHeader header,  String text,  int? defaultValue,  bool canAccept)?  integer,TResult? Function( InteractionHeader header,  String text,  String? defaultValue,  bool canAccept)?  keyword,TResult? Function( InteractionHeader header,  String text,  bool? defaultValue,  bool canAccept)?  confirm,TResult? Function( InteractionHeader header,  Vec2? anchor,  Vec2? lastPick,  List<Vec2> markers,  bool finishable)?  point,TResult? Function( InteractionHeader header,  Vec2? anchor,  Vec2? lastPick,  List<Vec2> markers)?  distance,TResult? Function( InteractionHeader header,  Vec2? anchor,  Vec2? lastPick,  List<Vec2> markers)?  angle,TResult? Function( InteractionHeader header,  int count,  int minCount,  bool canAccept,  bool single,  List<int> ids)?  selection,TResult? Function( InteractionHeader header,  Vec2? first)?  window,TResult? Function( InteractionHeader header,  List<Vec2> points,  bool closed,  bool canClose,  bool canFinish,  bool closeable,  String undoLabel,  String closeLabel,  String finishLabel)?  pointRun,}) {final _that = this;
switch (_that) {
case TextInteractionModel() when text != null:
return text(_that.header,_that.text,_that.defaultValue,_that.candidates,_that.canAccept);case NumberInteractionModel() when number != null:
return number(_that.header,_that.text,_that.defaultValue,_that.canAccept);case IntegerInteractionModel() when integer != null:
return integer(_that.header,_that.text,_that.defaultValue,_that.canAccept);case KeywordInteractionModel() when keyword != null:
return keyword(_that.header,_that.text,_that.defaultValue,_that.canAccept);case ConfirmInteractionModel() when confirm != null:
return confirm(_that.header,_that.text,_that.defaultValue,_that.canAccept);case PointInteractionModel() when point != null:
return point(_that.header,_that.anchor,_that.lastPick,_that.markers,_that.finishable);case DistanceInteractionModel() when distance != null:
return distance(_that.header,_that.anchor,_that.lastPick,_that.markers);case AngleInteractionModel() when angle != null:
return angle(_that.header,_that.anchor,_that.lastPick,_that.markers);case SelectionInteractionModel() when selection != null:
return selection(_that.header,_that.count,_that.minCount,_that.canAccept,_that.single,_that.ids);case WindowInteractionModel() when window != null:
return window(_that.header,_that.first);case PointRunInteractionModel() when pointRun != null:
return pointRun(_that.header,_that.points,_that.closed,_that.canClose,_that.canFinish,_that.closeable,_that.undoLabel,_that.closeLabel,_that.finishLabel);case _:
  return null;

}
}

}

/// @nodoc


class TextInteractionModel implements InteractionModel {
  const TextInteractionModel({required this.header, this.text = '', this.defaultValue, this.candidates, this.canAccept = true});
  

@override final  InteractionHeader header;
@JsonKey() final  String text;
 final  String? defaultValue;
 final  InputCandidates? candidates;
@JsonKey() final  bool canAccept;

/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TextInteractionModelCopyWith<TextInteractionModel> get copyWith => _$TextInteractionModelCopyWithImpl<TextInteractionModel>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TextInteractionModel&&(identical(other.header, header) || other.header == header)&&(identical(other.text, text) || other.text == text)&&(identical(other.defaultValue, defaultValue) || other.defaultValue == defaultValue)&&(identical(other.candidates, candidates) || other.candidates == candidates)&&(identical(other.canAccept, canAccept) || other.canAccept == canAccept));
}


@override
int get hashCode => Object.hash(runtimeType,header,text,defaultValue,candidates,canAccept);

@override
String toString() {
  return 'InteractionModel.text(header: $header, text: $text, defaultValue: $defaultValue, candidates: $candidates, canAccept: $canAccept)';
}


}

/// @nodoc
abstract mixin class $TextInteractionModelCopyWith<$Res> implements $InteractionModelCopyWith<$Res> {
  factory $TextInteractionModelCopyWith(TextInteractionModel value, $Res Function(TextInteractionModel) _then) = _$TextInteractionModelCopyWithImpl;
@override @useResult
$Res call({
 InteractionHeader header, String text, String? defaultValue, InputCandidates? candidates, bool canAccept
});


@override $InteractionHeaderCopyWith<$Res> get header;

}
/// @nodoc
class _$TextInteractionModelCopyWithImpl<$Res>
    implements $TextInteractionModelCopyWith<$Res> {
  _$TextInteractionModelCopyWithImpl(this._self, this._then);

  final TextInteractionModel _self;
  final $Res Function(TextInteractionModel) _then;

/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? header = null,Object? text = null,Object? defaultValue = freezed,Object? candidates = freezed,Object? canAccept = null,}) {
  return _then(TextInteractionModel(
header: null == header ? _self.header : header // ignore: cast_nullable_to_non_nullable
as InteractionHeader,text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,defaultValue: freezed == defaultValue ? _self.defaultValue : defaultValue // ignore: cast_nullable_to_non_nullable
as String?,candidates: freezed == candidates ? _self.candidates : candidates // ignore: cast_nullable_to_non_nullable
as InputCandidates?,canAccept: null == canAccept ? _self.canAccept : canAccept // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$InteractionHeaderCopyWith<$Res> get header {
  
  return $InteractionHeaderCopyWith<$Res>(_self.header, (value) {
    return _then(_self.copyWith(header: value));
  });
}
}

/// @nodoc


class NumberInteractionModel implements InteractionModel {
  const NumberInteractionModel({required this.header, this.text = '', this.defaultValue, this.canAccept = true});
  

@override final  InteractionHeader header;
@JsonKey() final  String text;
 final  double? defaultValue;
@JsonKey() final  bool canAccept;

/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$NumberInteractionModelCopyWith<NumberInteractionModel> get copyWith => _$NumberInteractionModelCopyWithImpl<NumberInteractionModel>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is NumberInteractionModel&&(identical(other.header, header) || other.header == header)&&(identical(other.text, text) || other.text == text)&&(identical(other.defaultValue, defaultValue) || other.defaultValue == defaultValue)&&(identical(other.canAccept, canAccept) || other.canAccept == canAccept));
}


@override
int get hashCode => Object.hash(runtimeType,header,text,defaultValue,canAccept);

@override
String toString() {
  return 'InteractionModel.number(header: $header, text: $text, defaultValue: $defaultValue, canAccept: $canAccept)';
}


}

/// @nodoc
abstract mixin class $NumberInteractionModelCopyWith<$Res> implements $InteractionModelCopyWith<$Res> {
  factory $NumberInteractionModelCopyWith(NumberInteractionModel value, $Res Function(NumberInteractionModel) _then) = _$NumberInteractionModelCopyWithImpl;
@override @useResult
$Res call({
 InteractionHeader header, String text, double? defaultValue, bool canAccept
});


@override $InteractionHeaderCopyWith<$Res> get header;

}
/// @nodoc
class _$NumberInteractionModelCopyWithImpl<$Res>
    implements $NumberInteractionModelCopyWith<$Res> {
  _$NumberInteractionModelCopyWithImpl(this._self, this._then);

  final NumberInteractionModel _self;
  final $Res Function(NumberInteractionModel) _then;

/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? header = null,Object? text = null,Object? defaultValue = freezed,Object? canAccept = null,}) {
  return _then(NumberInteractionModel(
header: null == header ? _self.header : header // ignore: cast_nullable_to_non_nullable
as InteractionHeader,text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,defaultValue: freezed == defaultValue ? _self.defaultValue : defaultValue // ignore: cast_nullable_to_non_nullable
as double?,canAccept: null == canAccept ? _self.canAccept : canAccept // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$InteractionHeaderCopyWith<$Res> get header {
  
  return $InteractionHeaderCopyWith<$Res>(_self.header, (value) {
    return _then(_self.copyWith(header: value));
  });
}
}

/// @nodoc


class IntegerInteractionModel implements InteractionModel {
  const IntegerInteractionModel({required this.header, this.text = '', this.defaultValue, this.canAccept = true});
  

@override final  InteractionHeader header;
@JsonKey() final  String text;
 final  int? defaultValue;
@JsonKey() final  bool canAccept;

/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$IntegerInteractionModelCopyWith<IntegerInteractionModel> get copyWith => _$IntegerInteractionModelCopyWithImpl<IntegerInteractionModel>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is IntegerInteractionModel&&(identical(other.header, header) || other.header == header)&&(identical(other.text, text) || other.text == text)&&(identical(other.defaultValue, defaultValue) || other.defaultValue == defaultValue)&&(identical(other.canAccept, canAccept) || other.canAccept == canAccept));
}


@override
int get hashCode => Object.hash(runtimeType,header,text,defaultValue,canAccept);

@override
String toString() {
  return 'InteractionModel.integer(header: $header, text: $text, defaultValue: $defaultValue, canAccept: $canAccept)';
}


}

/// @nodoc
abstract mixin class $IntegerInteractionModelCopyWith<$Res> implements $InteractionModelCopyWith<$Res> {
  factory $IntegerInteractionModelCopyWith(IntegerInteractionModel value, $Res Function(IntegerInteractionModel) _then) = _$IntegerInteractionModelCopyWithImpl;
@override @useResult
$Res call({
 InteractionHeader header, String text, int? defaultValue, bool canAccept
});


@override $InteractionHeaderCopyWith<$Res> get header;

}
/// @nodoc
class _$IntegerInteractionModelCopyWithImpl<$Res>
    implements $IntegerInteractionModelCopyWith<$Res> {
  _$IntegerInteractionModelCopyWithImpl(this._self, this._then);

  final IntegerInteractionModel _self;
  final $Res Function(IntegerInteractionModel) _then;

/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? header = null,Object? text = null,Object? defaultValue = freezed,Object? canAccept = null,}) {
  return _then(IntegerInteractionModel(
header: null == header ? _self.header : header // ignore: cast_nullable_to_non_nullable
as InteractionHeader,text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,defaultValue: freezed == defaultValue ? _self.defaultValue : defaultValue // ignore: cast_nullable_to_non_nullable
as int?,canAccept: null == canAccept ? _self.canAccept : canAccept // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$InteractionHeaderCopyWith<$Res> get header {
  
  return $InteractionHeaderCopyWith<$Res>(_self.header, (value) {
    return _then(_self.copyWith(header: value));
  });
}
}

/// @nodoc


class KeywordInteractionModel implements InteractionModel {
  const KeywordInteractionModel({required this.header, this.text = '', this.defaultValue, this.canAccept = true});
  

@override final  InteractionHeader header;
@JsonKey() final  String text;
 final  String? defaultValue;
@JsonKey() final  bool canAccept;

/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$KeywordInteractionModelCopyWith<KeywordInteractionModel> get copyWith => _$KeywordInteractionModelCopyWithImpl<KeywordInteractionModel>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is KeywordInteractionModel&&(identical(other.header, header) || other.header == header)&&(identical(other.text, text) || other.text == text)&&(identical(other.defaultValue, defaultValue) || other.defaultValue == defaultValue)&&(identical(other.canAccept, canAccept) || other.canAccept == canAccept));
}


@override
int get hashCode => Object.hash(runtimeType,header,text,defaultValue,canAccept);

@override
String toString() {
  return 'InteractionModel.keyword(header: $header, text: $text, defaultValue: $defaultValue, canAccept: $canAccept)';
}


}

/// @nodoc
abstract mixin class $KeywordInteractionModelCopyWith<$Res> implements $InteractionModelCopyWith<$Res> {
  factory $KeywordInteractionModelCopyWith(KeywordInteractionModel value, $Res Function(KeywordInteractionModel) _then) = _$KeywordInteractionModelCopyWithImpl;
@override @useResult
$Res call({
 InteractionHeader header, String text, String? defaultValue, bool canAccept
});


@override $InteractionHeaderCopyWith<$Res> get header;

}
/// @nodoc
class _$KeywordInteractionModelCopyWithImpl<$Res>
    implements $KeywordInteractionModelCopyWith<$Res> {
  _$KeywordInteractionModelCopyWithImpl(this._self, this._then);

  final KeywordInteractionModel _self;
  final $Res Function(KeywordInteractionModel) _then;

/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? header = null,Object? text = null,Object? defaultValue = freezed,Object? canAccept = null,}) {
  return _then(KeywordInteractionModel(
header: null == header ? _self.header : header // ignore: cast_nullable_to_non_nullable
as InteractionHeader,text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,defaultValue: freezed == defaultValue ? _self.defaultValue : defaultValue // ignore: cast_nullable_to_non_nullable
as String?,canAccept: null == canAccept ? _self.canAccept : canAccept // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$InteractionHeaderCopyWith<$Res> get header {
  
  return $InteractionHeaderCopyWith<$Res>(_self.header, (value) {
    return _then(_self.copyWith(header: value));
  });
}
}

/// @nodoc


class ConfirmInteractionModel implements InteractionModel {
  const ConfirmInteractionModel({required this.header, this.text = '', this.defaultValue, this.canAccept = true});
  

@override final  InteractionHeader header;
@JsonKey() final  String text;
 final  bool? defaultValue;
@JsonKey() final  bool canAccept;

/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ConfirmInteractionModelCopyWith<ConfirmInteractionModel> get copyWith => _$ConfirmInteractionModelCopyWithImpl<ConfirmInteractionModel>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ConfirmInteractionModel&&(identical(other.header, header) || other.header == header)&&(identical(other.text, text) || other.text == text)&&(identical(other.defaultValue, defaultValue) || other.defaultValue == defaultValue)&&(identical(other.canAccept, canAccept) || other.canAccept == canAccept));
}


@override
int get hashCode => Object.hash(runtimeType,header,text,defaultValue,canAccept);

@override
String toString() {
  return 'InteractionModel.confirm(header: $header, text: $text, defaultValue: $defaultValue, canAccept: $canAccept)';
}


}

/// @nodoc
abstract mixin class $ConfirmInteractionModelCopyWith<$Res> implements $InteractionModelCopyWith<$Res> {
  factory $ConfirmInteractionModelCopyWith(ConfirmInteractionModel value, $Res Function(ConfirmInteractionModel) _then) = _$ConfirmInteractionModelCopyWithImpl;
@override @useResult
$Res call({
 InteractionHeader header, String text, bool? defaultValue, bool canAccept
});


@override $InteractionHeaderCopyWith<$Res> get header;

}
/// @nodoc
class _$ConfirmInteractionModelCopyWithImpl<$Res>
    implements $ConfirmInteractionModelCopyWith<$Res> {
  _$ConfirmInteractionModelCopyWithImpl(this._self, this._then);

  final ConfirmInteractionModel _self;
  final $Res Function(ConfirmInteractionModel) _then;

/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? header = null,Object? text = null,Object? defaultValue = freezed,Object? canAccept = null,}) {
  return _then(ConfirmInteractionModel(
header: null == header ? _self.header : header // ignore: cast_nullable_to_non_nullable
as InteractionHeader,text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,defaultValue: freezed == defaultValue ? _self.defaultValue : defaultValue // ignore: cast_nullable_to_non_nullable
as bool?,canAccept: null == canAccept ? _self.canAccept : canAccept // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$InteractionHeaderCopyWith<$Res> get header {
  
  return $InteractionHeaderCopyWith<$Res>(_self.header, (value) {
    return _then(_self.copyWith(header: value));
  });
}
}

/// @nodoc


class PointInteractionModel implements InteractionModel {
  const PointInteractionModel({required this.header, this.anchor, this.lastPick, final  List<Vec2> markers = const [], this.finishable = false}): _markers = markers;
  

@override final  InteractionHeader header;
 final  Vec2? anchor;
 final  Vec2? lastPick;
 final  List<Vec2> _markers;
@JsonKey() List<Vec2> get markers {
  if (_markers is EqualUnmodifiableListView) return _markers;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_markers);
}

@JsonKey() final  bool finishable;

/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PointInteractionModelCopyWith<PointInteractionModel> get copyWith => _$PointInteractionModelCopyWithImpl<PointInteractionModel>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PointInteractionModel&&(identical(other.header, header) || other.header == header)&&(identical(other.anchor, anchor) || other.anchor == anchor)&&(identical(other.lastPick, lastPick) || other.lastPick == lastPick)&&const DeepCollectionEquality().equals(other._markers, _markers)&&(identical(other.finishable, finishable) || other.finishable == finishable));
}


@override
int get hashCode => Object.hash(runtimeType,header,anchor,lastPick,const DeepCollectionEquality().hash(_markers),finishable);

@override
String toString() {
  return 'InteractionModel.point(header: $header, anchor: $anchor, lastPick: $lastPick, markers: $markers, finishable: $finishable)';
}


}

/// @nodoc
abstract mixin class $PointInteractionModelCopyWith<$Res> implements $InteractionModelCopyWith<$Res> {
  factory $PointInteractionModelCopyWith(PointInteractionModel value, $Res Function(PointInteractionModel) _then) = _$PointInteractionModelCopyWithImpl;
@override @useResult
$Res call({
 InteractionHeader header, Vec2? anchor, Vec2? lastPick, List<Vec2> markers, bool finishable
});


@override $InteractionHeaderCopyWith<$Res> get header;

}
/// @nodoc
class _$PointInteractionModelCopyWithImpl<$Res>
    implements $PointInteractionModelCopyWith<$Res> {
  _$PointInteractionModelCopyWithImpl(this._self, this._then);

  final PointInteractionModel _self;
  final $Res Function(PointInteractionModel) _then;

/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? header = null,Object? anchor = freezed,Object? lastPick = freezed,Object? markers = null,Object? finishable = null,}) {
  return _then(PointInteractionModel(
header: null == header ? _self.header : header // ignore: cast_nullable_to_non_nullable
as InteractionHeader,anchor: freezed == anchor ? _self.anchor : anchor // ignore: cast_nullable_to_non_nullable
as Vec2?,lastPick: freezed == lastPick ? _self.lastPick : lastPick // ignore: cast_nullable_to_non_nullable
as Vec2?,markers: null == markers ? _self._markers : markers // ignore: cast_nullable_to_non_nullable
as List<Vec2>,finishable: null == finishable ? _self.finishable : finishable // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$InteractionHeaderCopyWith<$Res> get header {
  
  return $InteractionHeaderCopyWith<$Res>(_self.header, (value) {
    return _then(_self.copyWith(header: value));
  });
}
}

/// @nodoc


class DistanceInteractionModel implements InteractionModel {
  const DistanceInteractionModel({required this.header, this.anchor, this.lastPick, final  List<Vec2> markers = const []}): _markers = markers;
  

@override final  InteractionHeader header;
 final  Vec2? anchor;
 final  Vec2? lastPick;
 final  List<Vec2> _markers;
@JsonKey() List<Vec2> get markers {
  if (_markers is EqualUnmodifiableListView) return _markers;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_markers);
}


/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DistanceInteractionModelCopyWith<DistanceInteractionModel> get copyWith => _$DistanceInteractionModelCopyWithImpl<DistanceInteractionModel>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DistanceInteractionModel&&(identical(other.header, header) || other.header == header)&&(identical(other.anchor, anchor) || other.anchor == anchor)&&(identical(other.lastPick, lastPick) || other.lastPick == lastPick)&&const DeepCollectionEquality().equals(other._markers, _markers));
}


@override
int get hashCode => Object.hash(runtimeType,header,anchor,lastPick,const DeepCollectionEquality().hash(_markers));

@override
String toString() {
  return 'InteractionModel.distance(header: $header, anchor: $anchor, lastPick: $lastPick, markers: $markers)';
}


}

/// @nodoc
abstract mixin class $DistanceInteractionModelCopyWith<$Res> implements $InteractionModelCopyWith<$Res> {
  factory $DistanceInteractionModelCopyWith(DistanceInteractionModel value, $Res Function(DistanceInteractionModel) _then) = _$DistanceInteractionModelCopyWithImpl;
@override @useResult
$Res call({
 InteractionHeader header, Vec2? anchor, Vec2? lastPick, List<Vec2> markers
});


@override $InteractionHeaderCopyWith<$Res> get header;

}
/// @nodoc
class _$DistanceInteractionModelCopyWithImpl<$Res>
    implements $DistanceInteractionModelCopyWith<$Res> {
  _$DistanceInteractionModelCopyWithImpl(this._self, this._then);

  final DistanceInteractionModel _self;
  final $Res Function(DistanceInteractionModel) _then;

/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? header = null,Object? anchor = freezed,Object? lastPick = freezed,Object? markers = null,}) {
  return _then(DistanceInteractionModel(
header: null == header ? _self.header : header // ignore: cast_nullable_to_non_nullable
as InteractionHeader,anchor: freezed == anchor ? _self.anchor : anchor // ignore: cast_nullable_to_non_nullable
as Vec2?,lastPick: freezed == lastPick ? _self.lastPick : lastPick // ignore: cast_nullable_to_non_nullable
as Vec2?,markers: null == markers ? _self._markers : markers // ignore: cast_nullable_to_non_nullable
as List<Vec2>,
  ));
}

/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$InteractionHeaderCopyWith<$Res> get header {
  
  return $InteractionHeaderCopyWith<$Res>(_self.header, (value) {
    return _then(_self.copyWith(header: value));
  });
}
}

/// @nodoc


class AngleInteractionModel implements InteractionModel {
  const AngleInteractionModel({required this.header, this.anchor, this.lastPick, final  List<Vec2> markers = const []}): _markers = markers;
  

@override final  InteractionHeader header;
 final  Vec2? anchor;
 final  Vec2? lastPick;
 final  List<Vec2> _markers;
@JsonKey() List<Vec2> get markers {
  if (_markers is EqualUnmodifiableListView) return _markers;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_markers);
}


/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AngleInteractionModelCopyWith<AngleInteractionModel> get copyWith => _$AngleInteractionModelCopyWithImpl<AngleInteractionModel>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AngleInteractionModel&&(identical(other.header, header) || other.header == header)&&(identical(other.anchor, anchor) || other.anchor == anchor)&&(identical(other.lastPick, lastPick) || other.lastPick == lastPick)&&const DeepCollectionEquality().equals(other._markers, _markers));
}


@override
int get hashCode => Object.hash(runtimeType,header,anchor,lastPick,const DeepCollectionEquality().hash(_markers));

@override
String toString() {
  return 'InteractionModel.angle(header: $header, anchor: $anchor, lastPick: $lastPick, markers: $markers)';
}


}

/// @nodoc
abstract mixin class $AngleInteractionModelCopyWith<$Res> implements $InteractionModelCopyWith<$Res> {
  factory $AngleInteractionModelCopyWith(AngleInteractionModel value, $Res Function(AngleInteractionModel) _then) = _$AngleInteractionModelCopyWithImpl;
@override @useResult
$Res call({
 InteractionHeader header, Vec2? anchor, Vec2? lastPick, List<Vec2> markers
});


@override $InteractionHeaderCopyWith<$Res> get header;

}
/// @nodoc
class _$AngleInteractionModelCopyWithImpl<$Res>
    implements $AngleInteractionModelCopyWith<$Res> {
  _$AngleInteractionModelCopyWithImpl(this._self, this._then);

  final AngleInteractionModel _self;
  final $Res Function(AngleInteractionModel) _then;

/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? header = null,Object? anchor = freezed,Object? lastPick = freezed,Object? markers = null,}) {
  return _then(AngleInteractionModel(
header: null == header ? _self.header : header // ignore: cast_nullable_to_non_nullable
as InteractionHeader,anchor: freezed == anchor ? _self.anchor : anchor // ignore: cast_nullable_to_non_nullable
as Vec2?,lastPick: freezed == lastPick ? _self.lastPick : lastPick // ignore: cast_nullable_to_non_nullable
as Vec2?,markers: null == markers ? _self._markers : markers // ignore: cast_nullable_to_non_nullable
as List<Vec2>,
  ));
}

/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$InteractionHeaderCopyWith<$Res> get header {
  
  return $InteractionHeaderCopyWith<$Res>(_self.header, (value) {
    return _then(_self.copyWith(header: value));
  });
}
}

/// @nodoc


class SelectionInteractionModel implements InteractionModel {
  const SelectionInteractionModel({required this.header, this.count = 0, this.minCount = 1, this.canAccept = false, this.single = false, final  List<int> ids = const []}): _ids = ids;
  

@override final  InteractionHeader header;
@JsonKey() final  int count;
@JsonKey() final  int minCount;
@JsonKey() final  bool canAccept;
@JsonKey() final  bool single;
 final  List<int> _ids;
@JsonKey() List<int> get ids {
  if (_ids is EqualUnmodifiableListView) return _ids;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_ids);
}


/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SelectionInteractionModelCopyWith<SelectionInteractionModel> get copyWith => _$SelectionInteractionModelCopyWithImpl<SelectionInteractionModel>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SelectionInteractionModel&&(identical(other.header, header) || other.header == header)&&(identical(other.count, count) || other.count == count)&&(identical(other.minCount, minCount) || other.minCount == minCount)&&(identical(other.canAccept, canAccept) || other.canAccept == canAccept)&&(identical(other.single, single) || other.single == single)&&const DeepCollectionEquality().equals(other._ids, _ids));
}


@override
int get hashCode => Object.hash(runtimeType,header,count,minCount,canAccept,single,const DeepCollectionEquality().hash(_ids));

@override
String toString() {
  return 'InteractionModel.selection(header: $header, count: $count, minCount: $minCount, canAccept: $canAccept, single: $single, ids: $ids)';
}


}

/// @nodoc
abstract mixin class $SelectionInteractionModelCopyWith<$Res> implements $InteractionModelCopyWith<$Res> {
  factory $SelectionInteractionModelCopyWith(SelectionInteractionModel value, $Res Function(SelectionInteractionModel) _then) = _$SelectionInteractionModelCopyWithImpl;
@override @useResult
$Res call({
 InteractionHeader header, int count, int minCount, bool canAccept, bool single, List<int> ids
});


@override $InteractionHeaderCopyWith<$Res> get header;

}
/// @nodoc
class _$SelectionInteractionModelCopyWithImpl<$Res>
    implements $SelectionInteractionModelCopyWith<$Res> {
  _$SelectionInteractionModelCopyWithImpl(this._self, this._then);

  final SelectionInteractionModel _self;
  final $Res Function(SelectionInteractionModel) _then;

/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? header = null,Object? count = null,Object? minCount = null,Object? canAccept = null,Object? single = null,Object? ids = null,}) {
  return _then(SelectionInteractionModel(
header: null == header ? _self.header : header // ignore: cast_nullable_to_non_nullable
as InteractionHeader,count: null == count ? _self.count : count // ignore: cast_nullable_to_non_nullable
as int,minCount: null == minCount ? _self.minCount : minCount // ignore: cast_nullable_to_non_nullable
as int,canAccept: null == canAccept ? _self.canAccept : canAccept // ignore: cast_nullable_to_non_nullable
as bool,single: null == single ? _self.single : single // ignore: cast_nullable_to_non_nullable
as bool,ids: null == ids ? _self._ids : ids // ignore: cast_nullable_to_non_nullable
as List<int>,
  ));
}

/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$InteractionHeaderCopyWith<$Res> get header {
  
  return $InteractionHeaderCopyWith<$Res>(_self.header, (value) {
    return _then(_self.copyWith(header: value));
  });
}
}

/// @nodoc


class WindowInteractionModel implements InteractionModel {
  const WindowInteractionModel({required this.header, this.first});
  

@override final  InteractionHeader header;
 final  Vec2? first;

/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$WindowInteractionModelCopyWith<WindowInteractionModel> get copyWith => _$WindowInteractionModelCopyWithImpl<WindowInteractionModel>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is WindowInteractionModel&&(identical(other.header, header) || other.header == header)&&(identical(other.first, first) || other.first == first));
}


@override
int get hashCode => Object.hash(runtimeType,header,first);

@override
String toString() {
  return 'InteractionModel.window(header: $header, first: $first)';
}


}

/// @nodoc
abstract mixin class $WindowInteractionModelCopyWith<$Res> implements $InteractionModelCopyWith<$Res> {
  factory $WindowInteractionModelCopyWith(WindowInteractionModel value, $Res Function(WindowInteractionModel) _then) = _$WindowInteractionModelCopyWithImpl;
@override @useResult
$Res call({
 InteractionHeader header, Vec2? first
});


@override $InteractionHeaderCopyWith<$Res> get header;

}
/// @nodoc
class _$WindowInteractionModelCopyWithImpl<$Res>
    implements $WindowInteractionModelCopyWith<$Res> {
  _$WindowInteractionModelCopyWithImpl(this._self, this._then);

  final WindowInteractionModel _self;
  final $Res Function(WindowInteractionModel) _then;

/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? header = null,Object? first = freezed,}) {
  return _then(WindowInteractionModel(
header: null == header ? _self.header : header // ignore: cast_nullable_to_non_nullable
as InteractionHeader,first: freezed == first ? _self.first : first // ignore: cast_nullable_to_non_nullable
as Vec2?,
  ));
}

/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$InteractionHeaderCopyWith<$Res> get header {
  
  return $InteractionHeaderCopyWith<$Res>(_self.header, (value) {
    return _then(_self.copyWith(header: value));
  });
}
}

/// @nodoc


class PointRunInteractionModel implements InteractionModel {
  const PointRunInteractionModel({required this.header, final  List<Vec2> points = const [], this.closed = false, this.canClose = false, this.canFinish = false, this.closeable = false, this.undoLabel = 'Undo', this.closeLabel = 'Close', this.finishLabel = 'Finish'}): _points = points;
  

@override final  InteractionHeader header;
 final  List<Vec2> _points;
@JsonKey() List<Vec2> get points {
  if (_points is EqualUnmodifiableListView) return _points;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_points);
}

@JsonKey() final  bool closed;
@JsonKey() final  bool canClose;
@JsonKey() final  bool canFinish;
@JsonKey() final  bool closeable;
@JsonKey() final  String undoLabel;
@JsonKey() final  String closeLabel;
@JsonKey() final  String finishLabel;

/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PointRunInteractionModelCopyWith<PointRunInteractionModel> get copyWith => _$PointRunInteractionModelCopyWithImpl<PointRunInteractionModel>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PointRunInteractionModel&&(identical(other.header, header) || other.header == header)&&const DeepCollectionEquality().equals(other._points, _points)&&(identical(other.closed, closed) || other.closed == closed)&&(identical(other.canClose, canClose) || other.canClose == canClose)&&(identical(other.canFinish, canFinish) || other.canFinish == canFinish)&&(identical(other.closeable, closeable) || other.closeable == closeable)&&(identical(other.undoLabel, undoLabel) || other.undoLabel == undoLabel)&&(identical(other.closeLabel, closeLabel) || other.closeLabel == closeLabel)&&(identical(other.finishLabel, finishLabel) || other.finishLabel == finishLabel));
}


@override
int get hashCode => Object.hash(runtimeType,header,const DeepCollectionEquality().hash(_points),closed,canClose,canFinish,closeable,undoLabel,closeLabel,finishLabel);

@override
String toString() {
  return 'InteractionModel.pointRun(header: $header, points: $points, closed: $closed, canClose: $canClose, canFinish: $canFinish, closeable: $closeable, undoLabel: $undoLabel, closeLabel: $closeLabel, finishLabel: $finishLabel)';
}


}

/// @nodoc
abstract mixin class $PointRunInteractionModelCopyWith<$Res> implements $InteractionModelCopyWith<$Res> {
  factory $PointRunInteractionModelCopyWith(PointRunInteractionModel value, $Res Function(PointRunInteractionModel) _then) = _$PointRunInteractionModelCopyWithImpl;
@override @useResult
$Res call({
 InteractionHeader header, List<Vec2> points, bool closed, bool canClose, bool canFinish, bool closeable, String undoLabel, String closeLabel, String finishLabel
});


@override $InteractionHeaderCopyWith<$Res> get header;

}
/// @nodoc
class _$PointRunInteractionModelCopyWithImpl<$Res>
    implements $PointRunInteractionModelCopyWith<$Res> {
  _$PointRunInteractionModelCopyWithImpl(this._self, this._then);

  final PointRunInteractionModel _self;
  final $Res Function(PointRunInteractionModel) _then;

/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? header = null,Object? points = null,Object? closed = null,Object? canClose = null,Object? canFinish = null,Object? closeable = null,Object? undoLabel = null,Object? closeLabel = null,Object? finishLabel = null,}) {
  return _then(PointRunInteractionModel(
header: null == header ? _self.header : header // ignore: cast_nullable_to_non_nullable
as InteractionHeader,points: null == points ? _self._points : points // ignore: cast_nullable_to_non_nullable
as List<Vec2>,closed: null == closed ? _self.closed : closed // ignore: cast_nullable_to_non_nullable
as bool,canClose: null == canClose ? _self.canClose : canClose // ignore: cast_nullable_to_non_nullable
as bool,canFinish: null == canFinish ? _self.canFinish : canFinish // ignore: cast_nullable_to_non_nullable
as bool,closeable: null == closeable ? _self.closeable : closeable // ignore: cast_nullable_to_non_nullable
as bool,undoLabel: null == undoLabel ? _self.undoLabel : undoLabel // ignore: cast_nullable_to_non_nullable
as String,closeLabel: null == closeLabel ? _self.closeLabel : closeLabel // ignore: cast_nullable_to_non_nullable
as String,finishLabel: null == finishLabel ? _self.finishLabel : finishLabel // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

/// Create a copy of InteractionModel
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$InteractionHeaderCopyWith<$Res> get header {
  
  return $InteractionHeaderCopyWith<$Res>(_self.header, (value) {
    return _then(_self.copyWith(header: value));
  });
}
}

// dart format on
