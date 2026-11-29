// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'fonts.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$ShxFontWarningModel {

 ShxFontWarningKind get kind; String get path;/// Entry cap for [ShxFontWarningKind.tooManyEntries].
 int get limit;
/// Create a copy of ShxFontWarningModel
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ShxFontWarningModelCopyWith<ShxFontWarningModel> get copyWith => _$ShxFontWarningModelCopyWithImpl<ShxFontWarningModel>(this as ShxFontWarningModel, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ShxFontWarningModel&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.path, path) || other.path == path)&&(identical(other.limit, limit) || other.limit == limit));
}


@override
int get hashCode => Object.hash(runtimeType,kind,path,limit);

@override
String toString() {
  return 'ShxFontWarningModel(kind: $kind, path: $path, limit: $limit)';
}


}

/// @nodoc
abstract mixin class $ShxFontWarningModelCopyWith<$Res>  {
  factory $ShxFontWarningModelCopyWith(ShxFontWarningModel value, $Res Function(ShxFontWarningModel) _then) = _$ShxFontWarningModelCopyWithImpl;
@useResult
$Res call({
 ShxFontWarningKind kind, String path, int limit
});




}
/// @nodoc
class _$ShxFontWarningModelCopyWithImpl<$Res>
    implements $ShxFontWarningModelCopyWith<$Res> {
  _$ShxFontWarningModelCopyWithImpl(this._self, this._then);

  final ShxFontWarningModel _self;
  final $Res Function(ShxFontWarningModel) _then;

/// Create a copy of ShxFontWarningModel
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? kind = null,Object? path = null,Object? limit = null,}) {
  return _then(_self.copyWith(
kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as ShxFontWarningKind,path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,limit: null == limit ? _self.limit : limit // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [ShxFontWarningModel].
extension ShxFontWarningModelPatterns on ShxFontWarningModel {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ShxFontWarningModel value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ShxFontWarningModel() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ShxFontWarningModel value)  $default,){
final _that = this;
switch (_that) {
case _ShxFontWarningModel():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ShxFontWarningModel value)?  $default,){
final _that = this;
switch (_that) {
case _ShxFontWarningModel() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( ShxFontWarningKind kind,  String path,  int limit)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ShxFontWarningModel() when $default != null:
return $default(_that.kind,_that.path,_that.limit);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( ShxFontWarningKind kind,  String path,  int limit)  $default,) {final _that = this;
switch (_that) {
case _ShxFontWarningModel():
return $default(_that.kind,_that.path,_that.limit);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( ShxFontWarningKind kind,  String path,  int limit)?  $default,) {final _that = this;
switch (_that) {
case _ShxFontWarningModel() when $default != null:
return $default(_that.kind,_that.path,_that.limit);case _:
  return null;

}
}

}

/// @nodoc


class _ShxFontWarningModel implements ShxFontWarningModel {
  const _ShxFontWarningModel({required this.kind, required this.path, this.limit = 0});
  

@override final  ShxFontWarningKind kind;
@override final  String path;
/// Entry cap for [ShxFontWarningKind.tooManyEntries].
@override@JsonKey() final  int limit;

/// Create a copy of ShxFontWarningModel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ShxFontWarningModelCopyWith<_ShxFontWarningModel> get copyWith => __$ShxFontWarningModelCopyWithImpl<_ShxFontWarningModel>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ShxFontWarningModel&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.path, path) || other.path == path)&&(identical(other.limit, limit) || other.limit == limit));
}


@override
int get hashCode => Object.hash(runtimeType,kind,path,limit);

@override
String toString() {
  return 'ShxFontWarningModel(kind: $kind, path: $path, limit: $limit)';
}


}

/// @nodoc
abstract mixin class _$ShxFontWarningModelCopyWith<$Res> implements $ShxFontWarningModelCopyWith<$Res> {
  factory _$ShxFontWarningModelCopyWith(_ShxFontWarningModel value, $Res Function(_ShxFontWarningModel) _then) = __$ShxFontWarningModelCopyWithImpl;
@override @useResult
$Res call({
 ShxFontWarningKind kind, String path, int limit
});




}
/// @nodoc
class __$ShxFontWarningModelCopyWithImpl<$Res>
    implements _$ShxFontWarningModelCopyWith<$Res> {
  __$ShxFontWarningModelCopyWithImpl(this._self, this._then);

  final _ShxFontWarningModel _self;
  final $Res Function(_ShxFontWarningModel) _then;

/// Create a copy of ShxFontWarningModel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? kind = null,Object? path = null,Object? limit = null,}) {
  return _then(_ShxFontWarningModel(
kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as ShxFontWarningKind,path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,limit: null == limit ? _self.limit : limit // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc
mixin _$ShxFontCandidateMatchModel {

 String get path; List<String> get matchedFonts;
/// Create a copy of ShxFontCandidateMatchModel
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ShxFontCandidateMatchModelCopyWith<ShxFontCandidateMatchModel> get copyWith => _$ShxFontCandidateMatchModelCopyWithImpl<ShxFontCandidateMatchModel>(this as ShxFontCandidateMatchModel, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ShxFontCandidateMatchModel&&(identical(other.path, path) || other.path == path)&&const DeepCollectionEquality().equals(other.matchedFonts, matchedFonts));
}


@override
int get hashCode => Object.hash(runtimeType,path,const DeepCollectionEquality().hash(matchedFonts));

@override
String toString() {
  return 'ShxFontCandidateMatchModel(path: $path, matchedFonts: $matchedFonts)';
}


}

/// @nodoc
abstract mixin class $ShxFontCandidateMatchModelCopyWith<$Res>  {
  factory $ShxFontCandidateMatchModelCopyWith(ShxFontCandidateMatchModel value, $Res Function(ShxFontCandidateMatchModel) _then) = _$ShxFontCandidateMatchModelCopyWithImpl;
@useResult
$Res call({
 String path, List<String> matchedFonts
});




}
/// @nodoc
class _$ShxFontCandidateMatchModelCopyWithImpl<$Res>
    implements $ShxFontCandidateMatchModelCopyWith<$Res> {
  _$ShxFontCandidateMatchModelCopyWithImpl(this._self, this._then);

  final ShxFontCandidateMatchModel _self;
  final $Res Function(ShxFontCandidateMatchModel) _then;

/// Create a copy of ShxFontCandidateMatchModel
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? path = null,Object? matchedFonts = null,}) {
  return _then(_self.copyWith(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,matchedFonts: null == matchedFonts ? _self.matchedFonts : matchedFonts // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}

}


/// Adds pattern-matching-related methods to [ShxFontCandidateMatchModel].
extension ShxFontCandidateMatchModelPatterns on ShxFontCandidateMatchModel {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ShxFontCandidateMatchModel value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ShxFontCandidateMatchModel() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ShxFontCandidateMatchModel value)  $default,){
final _that = this;
switch (_that) {
case _ShxFontCandidateMatchModel():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ShxFontCandidateMatchModel value)?  $default,){
final _that = this;
switch (_that) {
case _ShxFontCandidateMatchModel() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String path,  List<String> matchedFonts)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ShxFontCandidateMatchModel() when $default != null:
return $default(_that.path,_that.matchedFonts);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String path,  List<String> matchedFonts)  $default,) {final _that = this;
switch (_that) {
case _ShxFontCandidateMatchModel():
return $default(_that.path,_that.matchedFonts);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String path,  List<String> matchedFonts)?  $default,) {final _that = this;
switch (_that) {
case _ShxFontCandidateMatchModel() when $default != null:
return $default(_that.path,_that.matchedFonts);case _:
  return null;

}
}

}

/// @nodoc


class _ShxFontCandidateMatchModel implements ShxFontCandidateMatchModel {
  const _ShxFontCandidateMatchModel({required this.path, final  List<String> matchedFonts = const []}): _matchedFonts = matchedFonts;
  

@override final  String path;
 final  List<String> _matchedFonts;
@override@JsonKey() List<String> get matchedFonts {
  if (_matchedFonts is EqualUnmodifiableListView) return _matchedFonts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_matchedFonts);
}


/// Create a copy of ShxFontCandidateMatchModel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ShxFontCandidateMatchModelCopyWith<_ShxFontCandidateMatchModel> get copyWith => __$ShxFontCandidateMatchModelCopyWithImpl<_ShxFontCandidateMatchModel>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ShxFontCandidateMatchModel&&(identical(other.path, path) || other.path == path)&&const DeepCollectionEquality().equals(other._matchedFonts, _matchedFonts));
}


@override
int get hashCode => Object.hash(runtimeType,path,const DeepCollectionEquality().hash(_matchedFonts));

@override
String toString() {
  return 'ShxFontCandidateMatchModel(path: $path, matchedFonts: $matchedFonts)';
}


}

/// @nodoc
abstract mixin class _$ShxFontCandidateMatchModelCopyWith<$Res> implements $ShxFontCandidateMatchModelCopyWith<$Res> {
  factory _$ShxFontCandidateMatchModelCopyWith(_ShxFontCandidateMatchModel value, $Res Function(_ShxFontCandidateMatchModel) _then) = __$ShxFontCandidateMatchModelCopyWithImpl;
@override @useResult
$Res call({
 String path, List<String> matchedFonts
});




}
/// @nodoc
class __$ShxFontCandidateMatchModelCopyWithImpl<$Res>
    implements _$ShxFontCandidateMatchModelCopyWith<$Res> {
  __$ShxFontCandidateMatchModelCopyWithImpl(this._self, this._then);

  final _ShxFontCandidateMatchModel _self;
  final $Res Function(_ShxFontCandidateMatchModel) _then;

/// Create a copy of ShxFontCandidateMatchModel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? path = null,Object? matchedFonts = null,}) {
  return _then(_ShxFontCandidateMatchModel(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,matchedFonts: null == matchedFonts ? _self._matchedFonts : matchedFonts // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}

/// @nodoc
mixin _$ShxFontPromptModel {

 String get drawingPath; List<String> get missingFonts; List<ShxFontCandidateMatchModel> get candidates;
/// Create a copy of ShxFontPromptModel
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ShxFontPromptModelCopyWith<ShxFontPromptModel> get copyWith => _$ShxFontPromptModelCopyWithImpl<ShxFontPromptModel>(this as ShxFontPromptModel, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ShxFontPromptModel&&(identical(other.drawingPath, drawingPath) || other.drawingPath == drawingPath)&&const DeepCollectionEquality().equals(other.missingFonts, missingFonts)&&const DeepCollectionEquality().equals(other.candidates, candidates));
}


@override
int get hashCode => Object.hash(runtimeType,drawingPath,const DeepCollectionEquality().hash(missingFonts),const DeepCollectionEquality().hash(candidates));

@override
String toString() {
  return 'ShxFontPromptModel(drawingPath: $drawingPath, missingFonts: $missingFonts, candidates: $candidates)';
}


}

/// @nodoc
abstract mixin class $ShxFontPromptModelCopyWith<$Res>  {
  factory $ShxFontPromptModelCopyWith(ShxFontPromptModel value, $Res Function(ShxFontPromptModel) _then) = _$ShxFontPromptModelCopyWithImpl;
@useResult
$Res call({
 String drawingPath, List<String> missingFonts, List<ShxFontCandidateMatchModel> candidates
});




}
/// @nodoc
class _$ShxFontPromptModelCopyWithImpl<$Res>
    implements $ShxFontPromptModelCopyWith<$Res> {
  _$ShxFontPromptModelCopyWithImpl(this._self, this._then);

  final ShxFontPromptModel _self;
  final $Res Function(ShxFontPromptModel) _then;

/// Create a copy of ShxFontPromptModel
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? drawingPath = null,Object? missingFonts = null,Object? candidates = null,}) {
  return _then(_self.copyWith(
drawingPath: null == drawingPath ? _self.drawingPath : drawingPath // ignore: cast_nullable_to_non_nullable
as String,missingFonts: null == missingFonts ? _self.missingFonts : missingFonts // ignore: cast_nullable_to_non_nullable
as List<String>,candidates: null == candidates ? _self.candidates : candidates // ignore: cast_nullable_to_non_nullable
as List<ShxFontCandidateMatchModel>,
  ));
}

}


/// Adds pattern-matching-related methods to [ShxFontPromptModel].
extension ShxFontPromptModelPatterns on ShxFontPromptModel {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ShxFontPromptModel value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ShxFontPromptModel() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ShxFontPromptModel value)  $default,){
final _that = this;
switch (_that) {
case _ShxFontPromptModel():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ShxFontPromptModel value)?  $default,){
final _that = this;
switch (_that) {
case _ShxFontPromptModel() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String drawingPath,  List<String> missingFonts,  List<ShxFontCandidateMatchModel> candidates)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ShxFontPromptModel() when $default != null:
return $default(_that.drawingPath,_that.missingFonts,_that.candidates);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String drawingPath,  List<String> missingFonts,  List<ShxFontCandidateMatchModel> candidates)  $default,) {final _that = this;
switch (_that) {
case _ShxFontPromptModel():
return $default(_that.drawingPath,_that.missingFonts,_that.candidates);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String drawingPath,  List<String> missingFonts,  List<ShxFontCandidateMatchModel> candidates)?  $default,) {final _that = this;
switch (_that) {
case _ShxFontPromptModel() when $default != null:
return $default(_that.drawingPath,_that.missingFonts,_that.candidates);case _:
  return null;

}
}

}

/// @nodoc


class _ShxFontPromptModel implements ShxFontPromptModel {
  const _ShxFontPromptModel({required this.drawingPath, final  List<String> missingFonts = const [], final  List<ShxFontCandidateMatchModel> candidates = const []}): _missingFonts = missingFonts,_candidates = candidates;
  

@override final  String drawingPath;
 final  List<String> _missingFonts;
@override@JsonKey() List<String> get missingFonts {
  if (_missingFonts is EqualUnmodifiableListView) return _missingFonts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_missingFonts);
}

 final  List<ShxFontCandidateMatchModel> _candidates;
@override@JsonKey() List<ShxFontCandidateMatchModel> get candidates {
  if (_candidates is EqualUnmodifiableListView) return _candidates;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_candidates);
}


/// Create a copy of ShxFontPromptModel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ShxFontPromptModelCopyWith<_ShxFontPromptModel> get copyWith => __$ShxFontPromptModelCopyWithImpl<_ShxFontPromptModel>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ShxFontPromptModel&&(identical(other.drawingPath, drawingPath) || other.drawingPath == drawingPath)&&const DeepCollectionEquality().equals(other._missingFonts, _missingFonts)&&const DeepCollectionEquality().equals(other._candidates, _candidates));
}


@override
int get hashCode => Object.hash(runtimeType,drawingPath,const DeepCollectionEquality().hash(_missingFonts),const DeepCollectionEquality().hash(_candidates));

@override
String toString() {
  return 'ShxFontPromptModel(drawingPath: $drawingPath, missingFonts: $missingFonts, candidates: $candidates)';
}


}

/// @nodoc
abstract mixin class _$ShxFontPromptModelCopyWith<$Res> implements $ShxFontPromptModelCopyWith<$Res> {
  factory _$ShxFontPromptModelCopyWith(_ShxFontPromptModel value, $Res Function(_ShxFontPromptModel) _then) = __$ShxFontPromptModelCopyWithImpl;
@override @useResult
$Res call({
 String drawingPath, List<String> missingFonts, List<ShxFontCandidateMatchModel> candidates
});




}
/// @nodoc
class __$ShxFontPromptModelCopyWithImpl<$Res>
    implements _$ShxFontPromptModelCopyWith<$Res> {
  __$ShxFontPromptModelCopyWithImpl(this._self, this._then);

  final _ShxFontPromptModel _self;
  final $Res Function(_ShxFontPromptModel) _then;

/// Create a copy of ShxFontPromptModel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? drawingPath = null,Object? missingFonts = null,Object? candidates = null,}) {
  return _then(_ShxFontPromptModel(
drawingPath: null == drawingPath ? _self.drawingPath : drawingPath // ignore: cast_nullable_to_non_nullable
as String,missingFonts: null == missingFonts ? _self._missingFonts : missingFonts // ignore: cast_nullable_to_non_nullable
as List<String>,candidates: null == candidates ? _self._candidates : candidates // ignore: cast_nullable_to_non_nullable
as List<ShxFontCandidateMatchModel>,
  ));
}


}

/// @nodoc
mixin _$ShxFontCountsModel {

 Map<String, int> get counts;
/// Create a copy of ShxFontCountsModel
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ShxFontCountsModelCopyWith<ShxFontCountsModel> get copyWith => _$ShxFontCountsModelCopyWithImpl<ShxFontCountsModel>(this as ShxFontCountsModel, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ShxFontCountsModel&&const DeepCollectionEquality().equals(other.counts, counts));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(counts));

@override
String toString() {
  return 'ShxFontCountsModel(counts: $counts)';
}


}

/// @nodoc
abstract mixin class $ShxFontCountsModelCopyWith<$Res>  {
  factory $ShxFontCountsModelCopyWith(ShxFontCountsModel value, $Res Function(ShxFontCountsModel) _then) = _$ShxFontCountsModelCopyWithImpl;
@useResult
$Res call({
 Map<String, int> counts
});




}
/// @nodoc
class _$ShxFontCountsModelCopyWithImpl<$Res>
    implements $ShxFontCountsModelCopyWith<$Res> {
  _$ShxFontCountsModelCopyWithImpl(this._self, this._then);

  final ShxFontCountsModel _self;
  final $Res Function(ShxFontCountsModel) _then;

/// Create a copy of ShxFontCountsModel
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? counts = null,}) {
  return _then(_self.copyWith(
counts: null == counts ? _self.counts : counts // ignore: cast_nullable_to_non_nullable
as Map<String, int>,
  ));
}

}


/// Adds pattern-matching-related methods to [ShxFontCountsModel].
extension ShxFontCountsModelPatterns on ShxFontCountsModel {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ShxFontCountsModel value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ShxFontCountsModel() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ShxFontCountsModel value)  $default,){
final _that = this;
switch (_that) {
case _ShxFontCountsModel():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ShxFontCountsModel value)?  $default,){
final _that = this;
switch (_that) {
case _ShxFontCountsModel() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( Map<String, int> counts)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ShxFontCountsModel() when $default != null:
return $default(_that.counts);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( Map<String, int> counts)  $default,) {final _that = this;
switch (_that) {
case _ShxFontCountsModel():
return $default(_that.counts);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( Map<String, int> counts)?  $default,) {final _that = this;
switch (_that) {
case _ShxFontCountsModel() when $default != null:
return $default(_that.counts);case _:
  return null;

}
}

}

/// @nodoc


class _ShxFontCountsModel implements ShxFontCountsModel {
  const _ShxFontCountsModel({final  Map<String, int> counts = const {}}): _counts = counts;
  

 final  Map<String, int> _counts;
@override@JsonKey() Map<String, int> get counts {
  if (_counts is EqualUnmodifiableMapView) return _counts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_counts);
}


/// Create a copy of ShxFontCountsModel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ShxFontCountsModelCopyWith<_ShxFontCountsModel> get copyWith => __$ShxFontCountsModelCopyWithImpl<_ShxFontCountsModel>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ShxFontCountsModel&&const DeepCollectionEquality().equals(other._counts, _counts));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(_counts));

@override
String toString() {
  return 'ShxFontCountsModel(counts: $counts)';
}


}

/// @nodoc
abstract mixin class _$ShxFontCountsModelCopyWith<$Res> implements $ShxFontCountsModelCopyWith<$Res> {
  factory _$ShxFontCountsModelCopyWith(_ShxFontCountsModel value, $Res Function(_ShxFontCountsModel) _then) = __$ShxFontCountsModelCopyWithImpl;
@override @useResult
$Res call({
 Map<String, int> counts
});




}
/// @nodoc
class __$ShxFontCountsModelCopyWithImpl<$Res>
    implements _$ShxFontCountsModelCopyWith<$Res> {
  __$ShxFontCountsModelCopyWithImpl(this._self, this._then);

  final _ShxFontCountsModel _self;
  final $Res Function(_ShxFontCountsModel) _then;

/// Create a copy of ShxFontCountsModel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? counts = null,}) {
  return _then(_ShxFontCountsModel(
counts: null == counts ? _self._counts : counts // ignore: cast_nullable_to_non_nullable
as Map<String, int>,
  ));
}


}

/// @nodoc
mixin _$ShxFontsModel {

 int get revision; List<String> get missingMainFonts; List<String> get missingBigFonts; List<ShxFontWarningModel> get warnings; bool get scanning; String? get drawingPath;
/// Create a copy of ShxFontsModel
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ShxFontsModelCopyWith<ShxFontsModel> get copyWith => _$ShxFontsModelCopyWithImpl<ShxFontsModel>(this as ShxFontsModel, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ShxFontsModel&&(identical(other.revision, revision) || other.revision == revision)&&const DeepCollectionEquality().equals(other.missingMainFonts, missingMainFonts)&&const DeepCollectionEquality().equals(other.missingBigFonts, missingBigFonts)&&const DeepCollectionEquality().equals(other.warnings, warnings)&&(identical(other.scanning, scanning) || other.scanning == scanning)&&(identical(other.drawingPath, drawingPath) || other.drawingPath == drawingPath));
}


@override
int get hashCode => Object.hash(runtimeType,revision,const DeepCollectionEquality().hash(missingMainFonts),const DeepCollectionEquality().hash(missingBigFonts),const DeepCollectionEquality().hash(warnings),scanning,drawingPath);

@override
String toString() {
  return 'ShxFontsModel(revision: $revision, missingMainFonts: $missingMainFonts, missingBigFonts: $missingBigFonts, warnings: $warnings, scanning: $scanning, drawingPath: $drawingPath)';
}


}

/// @nodoc
abstract mixin class $ShxFontsModelCopyWith<$Res>  {
  factory $ShxFontsModelCopyWith(ShxFontsModel value, $Res Function(ShxFontsModel) _then) = _$ShxFontsModelCopyWithImpl;
@useResult
$Res call({
 int revision, List<String> missingMainFonts, List<String> missingBigFonts, List<ShxFontWarningModel> warnings, bool scanning, String? drawingPath
});




}
/// @nodoc
class _$ShxFontsModelCopyWithImpl<$Res>
    implements $ShxFontsModelCopyWith<$Res> {
  _$ShxFontsModelCopyWithImpl(this._self, this._then);

  final ShxFontsModel _self;
  final $Res Function(ShxFontsModel) _then;

/// Create a copy of ShxFontsModel
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? revision = null,Object? missingMainFonts = null,Object? missingBigFonts = null,Object? warnings = null,Object? scanning = null,Object? drawingPath = freezed,}) {
  return _then(_self.copyWith(
revision: null == revision ? _self.revision : revision // ignore: cast_nullable_to_non_nullable
as int,missingMainFonts: null == missingMainFonts ? _self.missingMainFonts : missingMainFonts // ignore: cast_nullable_to_non_nullable
as List<String>,missingBigFonts: null == missingBigFonts ? _self.missingBigFonts : missingBigFonts // ignore: cast_nullable_to_non_nullable
as List<String>,warnings: null == warnings ? _self.warnings : warnings // ignore: cast_nullable_to_non_nullable
as List<ShxFontWarningModel>,scanning: null == scanning ? _self.scanning : scanning // ignore: cast_nullable_to_non_nullable
as bool,drawingPath: freezed == drawingPath ? _self.drawingPath : drawingPath // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [ShxFontsModel].
extension ShxFontsModelPatterns on ShxFontsModel {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ShxFontsModel value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ShxFontsModel() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ShxFontsModel value)  $default,){
final _that = this;
switch (_that) {
case _ShxFontsModel():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ShxFontsModel value)?  $default,){
final _that = this;
switch (_that) {
case _ShxFontsModel() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int revision,  List<String> missingMainFonts,  List<String> missingBigFonts,  List<ShxFontWarningModel> warnings,  bool scanning,  String? drawingPath)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ShxFontsModel() when $default != null:
return $default(_that.revision,_that.missingMainFonts,_that.missingBigFonts,_that.warnings,_that.scanning,_that.drawingPath);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int revision,  List<String> missingMainFonts,  List<String> missingBigFonts,  List<ShxFontWarningModel> warnings,  bool scanning,  String? drawingPath)  $default,) {final _that = this;
switch (_that) {
case _ShxFontsModel():
return $default(_that.revision,_that.missingMainFonts,_that.missingBigFonts,_that.warnings,_that.scanning,_that.drawingPath);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int revision,  List<String> missingMainFonts,  List<String> missingBigFonts,  List<ShxFontWarningModel> warnings,  bool scanning,  String? drawingPath)?  $default,) {final _that = this;
switch (_that) {
case _ShxFontsModel() when $default != null:
return $default(_that.revision,_that.missingMainFonts,_that.missingBigFonts,_that.warnings,_that.scanning,_that.drawingPath);case _:
  return null;

}
}

}

/// @nodoc


class _ShxFontsModel extends ShxFontsModel {
  const _ShxFontsModel({this.revision = 0, final  List<String> missingMainFonts = const [], final  List<String> missingBigFonts = const [], final  List<ShxFontWarningModel> warnings = const [], this.scanning = false, this.drawingPath}): _missingMainFonts = missingMainFonts,_missingBigFonts = missingBigFonts,_warnings = warnings,super._();
  

@override@JsonKey() final  int revision;
 final  List<String> _missingMainFonts;
@override@JsonKey() List<String> get missingMainFonts {
  if (_missingMainFonts is EqualUnmodifiableListView) return _missingMainFonts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_missingMainFonts);
}

 final  List<String> _missingBigFonts;
@override@JsonKey() List<String> get missingBigFonts {
  if (_missingBigFonts is EqualUnmodifiableListView) return _missingBigFonts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_missingBigFonts);
}

 final  List<ShxFontWarningModel> _warnings;
@override@JsonKey() List<ShxFontWarningModel> get warnings {
  if (_warnings is EqualUnmodifiableListView) return _warnings;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_warnings);
}

@override@JsonKey() final  bool scanning;
@override final  String? drawingPath;

/// Create a copy of ShxFontsModel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ShxFontsModelCopyWith<_ShxFontsModel> get copyWith => __$ShxFontsModelCopyWithImpl<_ShxFontsModel>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ShxFontsModel&&(identical(other.revision, revision) || other.revision == revision)&&const DeepCollectionEquality().equals(other._missingMainFonts, _missingMainFonts)&&const DeepCollectionEquality().equals(other._missingBigFonts, _missingBigFonts)&&const DeepCollectionEquality().equals(other._warnings, _warnings)&&(identical(other.scanning, scanning) || other.scanning == scanning)&&(identical(other.drawingPath, drawingPath) || other.drawingPath == drawingPath));
}


@override
int get hashCode => Object.hash(runtimeType,revision,const DeepCollectionEquality().hash(_missingMainFonts),const DeepCollectionEquality().hash(_missingBigFonts),const DeepCollectionEquality().hash(_warnings),scanning,drawingPath);

@override
String toString() {
  return 'ShxFontsModel(revision: $revision, missingMainFonts: $missingMainFonts, missingBigFonts: $missingBigFonts, warnings: $warnings, scanning: $scanning, drawingPath: $drawingPath)';
}


}

/// @nodoc
abstract mixin class _$ShxFontsModelCopyWith<$Res> implements $ShxFontsModelCopyWith<$Res> {
  factory _$ShxFontsModelCopyWith(_ShxFontsModel value, $Res Function(_ShxFontsModel) _then) = __$ShxFontsModelCopyWithImpl;
@override @useResult
$Res call({
 int revision, List<String> missingMainFonts, List<String> missingBigFonts, List<ShxFontWarningModel> warnings, bool scanning, String? drawingPath
});




}
/// @nodoc
class __$ShxFontsModelCopyWithImpl<$Res>
    implements _$ShxFontsModelCopyWith<$Res> {
  __$ShxFontsModelCopyWithImpl(this._self, this._then);

  final _ShxFontsModel _self;
  final $Res Function(_ShxFontsModel) _then;

/// Create a copy of ShxFontsModel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? revision = null,Object? missingMainFonts = null,Object? missingBigFonts = null,Object? warnings = null,Object? scanning = null,Object? drawingPath = freezed,}) {
  return _then(_ShxFontsModel(
revision: null == revision ? _self.revision : revision // ignore: cast_nullable_to_non_nullable
as int,missingMainFonts: null == missingMainFonts ? _self._missingMainFonts : missingMainFonts // ignore: cast_nullable_to_non_nullable
as List<String>,missingBigFonts: null == missingBigFonts ? _self._missingBigFonts : missingBigFonts // ignore: cast_nullable_to_non_nullable
as List<String>,warnings: null == warnings ? _self._warnings : warnings // ignore: cast_nullable_to_non_nullable
as List<ShxFontWarningModel>,scanning: null == scanning ? _self.scanning : scanning // ignore: cast_nullable_to_non_nullable
as bool,drawingPath: freezed == drawingPath ? _self.drawingPath : drawingPath // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
