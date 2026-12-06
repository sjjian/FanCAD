// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'input_state.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$InputStateModel {

 String get text; String? get error; bool get canAccept; bool get hasCandidateSource; List<InputCandidate> get candidates; bool get candidatesOpen; int get highlighted; bool get allowFreeText; String? get emptyLabel;
/// Create a copy of InputStateModel
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$InputStateModelCopyWith<InputStateModel> get copyWith => _$InputStateModelCopyWithImpl<InputStateModel>(this as InputStateModel, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is InputStateModel&&(identical(other.text, text) || other.text == text)&&(identical(other.error, error) || other.error == error)&&(identical(other.canAccept, canAccept) || other.canAccept == canAccept)&&(identical(other.hasCandidateSource, hasCandidateSource) || other.hasCandidateSource == hasCandidateSource)&&const DeepCollectionEquality().equals(other.candidates, candidates)&&(identical(other.candidatesOpen, candidatesOpen) || other.candidatesOpen == candidatesOpen)&&(identical(other.highlighted, highlighted) || other.highlighted == highlighted)&&(identical(other.allowFreeText, allowFreeText) || other.allowFreeText == allowFreeText)&&(identical(other.emptyLabel, emptyLabel) || other.emptyLabel == emptyLabel));
}


@override
int get hashCode => Object.hash(runtimeType,text,error,canAccept,hasCandidateSource,const DeepCollectionEquality().hash(candidates),candidatesOpen,highlighted,allowFreeText,emptyLabel);

@override
String toString() {
  return 'InputStateModel(text: $text, error: $error, canAccept: $canAccept, hasCandidateSource: $hasCandidateSource, candidates: $candidates, candidatesOpen: $candidatesOpen, highlighted: $highlighted, allowFreeText: $allowFreeText, emptyLabel: $emptyLabel)';
}


}

/// @nodoc
abstract mixin class $InputStateModelCopyWith<$Res>  {
  factory $InputStateModelCopyWith(InputStateModel value, $Res Function(InputStateModel) _then) = _$InputStateModelCopyWithImpl;
@useResult
$Res call({
 String text, String? error, bool canAccept, bool hasCandidateSource, List<InputCandidate> candidates, bool candidatesOpen, int highlighted, bool allowFreeText, String? emptyLabel
});




}
/// @nodoc
class _$InputStateModelCopyWithImpl<$Res>
    implements $InputStateModelCopyWith<$Res> {
  _$InputStateModelCopyWithImpl(this._self, this._then);

  final InputStateModel _self;
  final $Res Function(InputStateModel) _then;

/// Create a copy of InputStateModel
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? text = null,Object? error = freezed,Object? canAccept = null,Object? hasCandidateSource = null,Object? candidates = null,Object? candidatesOpen = null,Object? highlighted = null,Object? allowFreeText = null,Object? emptyLabel = freezed,}) {
  return _then(_self.copyWith(
text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,error: freezed == error ? _self.error : error // ignore: cast_nullable_to_non_nullable
as String?,canAccept: null == canAccept ? _self.canAccept : canAccept // ignore: cast_nullable_to_non_nullable
as bool,hasCandidateSource: null == hasCandidateSource ? _self.hasCandidateSource : hasCandidateSource // ignore: cast_nullable_to_non_nullable
as bool,candidates: null == candidates ? _self.candidates : candidates // ignore: cast_nullable_to_non_nullable
as List<InputCandidate>,candidatesOpen: null == candidatesOpen ? _self.candidatesOpen : candidatesOpen // ignore: cast_nullable_to_non_nullable
as bool,highlighted: null == highlighted ? _self.highlighted : highlighted // ignore: cast_nullable_to_non_nullable
as int,allowFreeText: null == allowFreeText ? _self.allowFreeText : allowFreeText // ignore: cast_nullable_to_non_nullable
as bool,emptyLabel: freezed == emptyLabel ? _self.emptyLabel : emptyLabel // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [InputStateModel].
extension InputStateModelPatterns on InputStateModel {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _InputStateModel value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _InputStateModel() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _InputStateModel value)  $default,){
final _that = this;
switch (_that) {
case _InputStateModel():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _InputStateModel value)?  $default,){
final _that = this;
switch (_that) {
case _InputStateModel() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String text,  String? error,  bool canAccept,  bool hasCandidateSource,  List<InputCandidate> candidates,  bool candidatesOpen,  int highlighted,  bool allowFreeText,  String? emptyLabel)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _InputStateModel() when $default != null:
return $default(_that.text,_that.error,_that.canAccept,_that.hasCandidateSource,_that.candidates,_that.candidatesOpen,_that.highlighted,_that.allowFreeText,_that.emptyLabel);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String text,  String? error,  bool canAccept,  bool hasCandidateSource,  List<InputCandidate> candidates,  bool candidatesOpen,  int highlighted,  bool allowFreeText,  String? emptyLabel)  $default,) {final _that = this;
switch (_that) {
case _InputStateModel():
return $default(_that.text,_that.error,_that.canAccept,_that.hasCandidateSource,_that.candidates,_that.candidatesOpen,_that.highlighted,_that.allowFreeText,_that.emptyLabel);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String text,  String? error,  bool canAccept,  bool hasCandidateSource,  List<InputCandidate> candidates,  bool candidatesOpen,  int highlighted,  bool allowFreeText,  String? emptyLabel)?  $default,) {final _that = this;
switch (_that) {
case _InputStateModel() when $default != null:
return $default(_that.text,_that.error,_that.canAccept,_that.hasCandidateSource,_that.candidates,_that.candidatesOpen,_that.highlighted,_that.allowFreeText,_that.emptyLabel);case _:
  return null;

}
}

}

/// @nodoc


class _InputStateModel extends InputStateModel {
  const _InputStateModel({this.text = '', this.error, this.canAccept = false, this.hasCandidateSource = false, final  List<InputCandidate> candidates = const <InputCandidate>[], this.candidatesOpen = false, this.highlighted = 0, this.allowFreeText = true, this.emptyLabel}): _candidates = candidates,super._();
  

@override@JsonKey() final  String text;
@override final  String? error;
@override@JsonKey() final  bool canAccept;
@override@JsonKey() final  bool hasCandidateSource;
 final  List<InputCandidate> _candidates;
@override@JsonKey() List<InputCandidate> get candidates {
  if (_candidates is EqualUnmodifiableListView) return _candidates;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_candidates);
}

@override@JsonKey() final  bool candidatesOpen;
@override@JsonKey() final  int highlighted;
@override@JsonKey() final  bool allowFreeText;
@override final  String? emptyLabel;

/// Create a copy of InputStateModel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$InputStateModelCopyWith<_InputStateModel> get copyWith => __$InputStateModelCopyWithImpl<_InputStateModel>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _InputStateModel&&(identical(other.text, text) || other.text == text)&&(identical(other.error, error) || other.error == error)&&(identical(other.canAccept, canAccept) || other.canAccept == canAccept)&&(identical(other.hasCandidateSource, hasCandidateSource) || other.hasCandidateSource == hasCandidateSource)&&const DeepCollectionEquality().equals(other._candidates, _candidates)&&(identical(other.candidatesOpen, candidatesOpen) || other.candidatesOpen == candidatesOpen)&&(identical(other.highlighted, highlighted) || other.highlighted == highlighted)&&(identical(other.allowFreeText, allowFreeText) || other.allowFreeText == allowFreeText)&&(identical(other.emptyLabel, emptyLabel) || other.emptyLabel == emptyLabel));
}


@override
int get hashCode => Object.hash(runtimeType,text,error,canAccept,hasCandidateSource,const DeepCollectionEquality().hash(_candidates),candidatesOpen,highlighted,allowFreeText,emptyLabel);

@override
String toString() {
  return 'InputStateModel(text: $text, error: $error, canAccept: $canAccept, hasCandidateSource: $hasCandidateSource, candidates: $candidates, candidatesOpen: $candidatesOpen, highlighted: $highlighted, allowFreeText: $allowFreeText, emptyLabel: $emptyLabel)';
}


}

/// @nodoc
abstract mixin class _$InputStateModelCopyWith<$Res> implements $InputStateModelCopyWith<$Res> {
  factory _$InputStateModelCopyWith(_InputStateModel value, $Res Function(_InputStateModel) _then) = __$InputStateModelCopyWithImpl;
@override @useResult
$Res call({
 String text, String? error, bool canAccept, bool hasCandidateSource, List<InputCandidate> candidates, bool candidatesOpen, int highlighted, bool allowFreeText, String? emptyLabel
});




}
/// @nodoc
class __$InputStateModelCopyWithImpl<$Res>
    implements _$InputStateModelCopyWith<$Res> {
  __$InputStateModelCopyWithImpl(this._self, this._then);

  final _InputStateModel _self;
  final $Res Function(_InputStateModel) _then;

/// Create a copy of InputStateModel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? text = null,Object? error = freezed,Object? canAccept = null,Object? hasCandidateSource = null,Object? candidates = null,Object? candidatesOpen = null,Object? highlighted = null,Object? allowFreeText = null,Object? emptyLabel = freezed,}) {
  return _then(_InputStateModel(
text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,error: freezed == error ? _self.error : error // ignore: cast_nullable_to_non_nullable
as String?,canAccept: null == canAccept ? _self.canAccept : canAccept // ignore: cast_nullable_to_non_nullable
as bool,hasCandidateSource: null == hasCandidateSource ? _self.hasCandidateSource : hasCandidateSource // ignore: cast_nullable_to_non_nullable
as bool,candidates: null == candidates ? _self._candidates : candidates // ignore: cast_nullable_to_non_nullable
as List<InputCandidate>,candidatesOpen: null == candidatesOpen ? _self.candidatesOpen : candidatesOpen // ignore: cast_nullable_to_non_nullable
as bool,highlighted: null == highlighted ? _self.highlighted : highlighted // ignore: cast_nullable_to_non_nullable
as int,allowFreeText: null == allowFreeText ? _self.allowFreeText : allowFreeText // ignore: cast_nullable_to_non_nullable
as bool,emptyLabel: freezed == emptyLabel ? _self.emptyLabel : emptyLabel // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
