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
mixin _$ShxFontDirectoryModel {

 String get path; ShxFontOrigin get origin; ShxDirectoryStatus get status; int get fontCount;
/// Create a copy of ShxFontDirectoryModel
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ShxFontDirectoryModelCopyWith<ShxFontDirectoryModel> get copyWith => _$ShxFontDirectoryModelCopyWithImpl<ShxFontDirectoryModel>(this as ShxFontDirectoryModel, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ShxFontDirectoryModel&&(identical(other.path, path) || other.path == path)&&(identical(other.origin, origin) || other.origin == origin)&&(identical(other.status, status) || other.status == status)&&(identical(other.fontCount, fontCount) || other.fontCount == fontCount));
}


@override
int get hashCode => Object.hash(runtimeType,path,origin,status,fontCount);

@override
String toString() {
  return 'ShxFontDirectoryModel(path: $path, origin: $origin, status: $status, fontCount: $fontCount)';
}


}

/// @nodoc
abstract mixin class $ShxFontDirectoryModelCopyWith<$Res>  {
  factory $ShxFontDirectoryModelCopyWith(ShxFontDirectoryModel value, $Res Function(ShxFontDirectoryModel) _then) = _$ShxFontDirectoryModelCopyWithImpl;
@useResult
$Res call({
 String path, ShxFontOrigin origin, ShxDirectoryStatus status, int fontCount
});




}
/// @nodoc
class _$ShxFontDirectoryModelCopyWithImpl<$Res>
    implements $ShxFontDirectoryModelCopyWith<$Res> {
  _$ShxFontDirectoryModelCopyWithImpl(this._self, this._then);

  final ShxFontDirectoryModel _self;
  final $Res Function(ShxFontDirectoryModel) _then;

/// Create a copy of ShxFontDirectoryModel
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? path = null,Object? origin = null,Object? status = null,Object? fontCount = null,}) {
  return _then(_self.copyWith(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,origin: null == origin ? _self.origin : origin // ignore: cast_nullable_to_non_nullable
as ShxFontOrigin,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as ShxDirectoryStatus,fontCount: null == fontCount ? _self.fontCount : fontCount // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [ShxFontDirectoryModel].
extension ShxFontDirectoryModelPatterns on ShxFontDirectoryModel {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ShxFontDirectoryModel value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ShxFontDirectoryModel() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ShxFontDirectoryModel value)  $default,){
final _that = this;
switch (_that) {
case _ShxFontDirectoryModel():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ShxFontDirectoryModel value)?  $default,){
final _that = this;
switch (_that) {
case _ShxFontDirectoryModel() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String path,  ShxFontOrigin origin,  ShxDirectoryStatus status,  int fontCount)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ShxFontDirectoryModel() when $default != null:
return $default(_that.path,_that.origin,_that.status,_that.fontCount);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String path,  ShxFontOrigin origin,  ShxDirectoryStatus status,  int fontCount)  $default,) {final _that = this;
switch (_that) {
case _ShxFontDirectoryModel():
return $default(_that.path,_that.origin,_that.status,_that.fontCount);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String path,  ShxFontOrigin origin,  ShxDirectoryStatus status,  int fontCount)?  $default,) {final _that = this;
switch (_that) {
case _ShxFontDirectoryModel() when $default != null:
return $default(_that.path,_that.origin,_that.status,_that.fontCount);case _:
  return null;

}
}

}

/// @nodoc


class _ShxFontDirectoryModel extends ShxFontDirectoryModel {
  const _ShxFontDirectoryModel({required this.path, required this.origin, this.status = ShxDirectoryStatus.ready, this.fontCount = 0}): super._();
  

@override final  String path;
@override final  ShxFontOrigin origin;
@override@JsonKey() final  ShxDirectoryStatus status;
@override@JsonKey() final  int fontCount;

/// Create a copy of ShxFontDirectoryModel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ShxFontDirectoryModelCopyWith<_ShxFontDirectoryModel> get copyWith => __$ShxFontDirectoryModelCopyWithImpl<_ShxFontDirectoryModel>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ShxFontDirectoryModel&&(identical(other.path, path) || other.path == path)&&(identical(other.origin, origin) || other.origin == origin)&&(identical(other.status, status) || other.status == status)&&(identical(other.fontCount, fontCount) || other.fontCount == fontCount));
}


@override
int get hashCode => Object.hash(runtimeType,path,origin,status,fontCount);

@override
String toString() {
  return 'ShxFontDirectoryModel(path: $path, origin: $origin, status: $status, fontCount: $fontCount)';
}


}

/// @nodoc
abstract mixin class _$ShxFontDirectoryModelCopyWith<$Res> implements $ShxFontDirectoryModelCopyWith<$Res> {
  factory _$ShxFontDirectoryModelCopyWith(_ShxFontDirectoryModel value, $Res Function(_ShxFontDirectoryModel) _then) = __$ShxFontDirectoryModelCopyWithImpl;
@override @useResult
$Res call({
 String path, ShxFontOrigin origin, ShxDirectoryStatus status, int fontCount
});




}
/// @nodoc
class __$ShxFontDirectoryModelCopyWithImpl<$Res>
    implements _$ShxFontDirectoryModelCopyWith<$Res> {
  __$ShxFontDirectoryModelCopyWithImpl(this._self, this._then);

  final _ShxFontDirectoryModel _self;
  final $Res Function(_ShxFontDirectoryModel) _then;

/// Create a copy of ShxFontDirectoryModel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? path = null,Object? origin = null,Object? status = null,Object? fontCount = null,}) {
  return _then(_ShxFontDirectoryModel(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,origin: null == origin ? _self.origin : origin // ignore: cast_nullable_to_non_nullable
as ShxFontOrigin,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as ShxDirectoryStatus,fontCount: null == fontCount ? _self.fontCount : fontCount // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc
mixin _$ShxFontsModel {

 int get revision; List<ShxFontDirectoryModel> get directories; int get loadedFamilies; List<String> get families; List<String> get missingMainFonts; List<String> get missingBigFonts; List<String> get warnings; bool get scanning; String? get drawingPath;
/// Create a copy of ShxFontsModel
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ShxFontsModelCopyWith<ShxFontsModel> get copyWith => _$ShxFontsModelCopyWithImpl<ShxFontsModel>(this as ShxFontsModel, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ShxFontsModel&&(identical(other.revision, revision) || other.revision == revision)&&const DeepCollectionEquality().equals(other.directories, directories)&&(identical(other.loadedFamilies, loadedFamilies) || other.loadedFamilies == loadedFamilies)&&const DeepCollectionEquality().equals(other.families, families)&&const DeepCollectionEquality().equals(other.missingMainFonts, missingMainFonts)&&const DeepCollectionEquality().equals(other.missingBigFonts, missingBigFonts)&&const DeepCollectionEquality().equals(other.warnings, warnings)&&(identical(other.scanning, scanning) || other.scanning == scanning)&&(identical(other.drawingPath, drawingPath) || other.drawingPath == drawingPath));
}


@override
int get hashCode => Object.hash(runtimeType,revision,const DeepCollectionEquality().hash(directories),loadedFamilies,const DeepCollectionEquality().hash(families),const DeepCollectionEquality().hash(missingMainFonts),const DeepCollectionEquality().hash(missingBigFonts),const DeepCollectionEquality().hash(warnings),scanning,drawingPath);

@override
String toString() {
  return 'ShxFontsModel(revision: $revision, directories: $directories, loadedFamilies: $loadedFamilies, families: $families, missingMainFonts: $missingMainFonts, missingBigFonts: $missingBigFonts, warnings: $warnings, scanning: $scanning, drawingPath: $drawingPath)';
}


}

/// @nodoc
abstract mixin class $ShxFontsModelCopyWith<$Res>  {
  factory $ShxFontsModelCopyWith(ShxFontsModel value, $Res Function(ShxFontsModel) _then) = _$ShxFontsModelCopyWithImpl;
@useResult
$Res call({
 int revision, List<ShxFontDirectoryModel> directories, int loadedFamilies, List<String> families, List<String> missingMainFonts, List<String> missingBigFonts, List<String> warnings, bool scanning, String? drawingPath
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
@pragma('vm:prefer-inline') @override $Res call({Object? revision = null,Object? directories = null,Object? loadedFamilies = null,Object? families = null,Object? missingMainFonts = null,Object? missingBigFonts = null,Object? warnings = null,Object? scanning = null,Object? drawingPath = freezed,}) {
  return _then(_self.copyWith(
revision: null == revision ? _self.revision : revision // ignore: cast_nullable_to_non_nullable
as int,directories: null == directories ? _self.directories : directories // ignore: cast_nullable_to_non_nullable
as List<ShxFontDirectoryModel>,loadedFamilies: null == loadedFamilies ? _self.loadedFamilies : loadedFamilies // ignore: cast_nullable_to_non_nullable
as int,families: null == families ? _self.families : families // ignore: cast_nullable_to_non_nullable
as List<String>,missingMainFonts: null == missingMainFonts ? _self.missingMainFonts : missingMainFonts // ignore: cast_nullable_to_non_nullable
as List<String>,missingBigFonts: null == missingBigFonts ? _self.missingBigFonts : missingBigFonts // ignore: cast_nullable_to_non_nullable
as List<String>,warnings: null == warnings ? _self.warnings : warnings // ignore: cast_nullable_to_non_nullable
as List<String>,scanning: null == scanning ? _self.scanning : scanning // ignore: cast_nullable_to_non_nullable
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int revision,  List<ShxFontDirectoryModel> directories,  int loadedFamilies,  List<String> families,  List<String> missingMainFonts,  List<String> missingBigFonts,  List<String> warnings,  bool scanning,  String? drawingPath)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ShxFontsModel() when $default != null:
return $default(_that.revision,_that.directories,_that.loadedFamilies,_that.families,_that.missingMainFonts,_that.missingBigFonts,_that.warnings,_that.scanning,_that.drawingPath);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int revision,  List<ShxFontDirectoryModel> directories,  int loadedFamilies,  List<String> families,  List<String> missingMainFonts,  List<String> missingBigFonts,  List<String> warnings,  bool scanning,  String? drawingPath)  $default,) {final _that = this;
switch (_that) {
case _ShxFontsModel():
return $default(_that.revision,_that.directories,_that.loadedFamilies,_that.families,_that.missingMainFonts,_that.missingBigFonts,_that.warnings,_that.scanning,_that.drawingPath);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int revision,  List<ShxFontDirectoryModel> directories,  int loadedFamilies,  List<String> families,  List<String> missingMainFonts,  List<String> missingBigFonts,  List<String> warnings,  bool scanning,  String? drawingPath)?  $default,) {final _that = this;
switch (_that) {
case _ShxFontsModel() when $default != null:
return $default(_that.revision,_that.directories,_that.loadedFamilies,_that.families,_that.missingMainFonts,_that.missingBigFonts,_that.warnings,_that.scanning,_that.drawingPath);case _:
  return null;

}
}

}

/// @nodoc


class _ShxFontsModel extends ShxFontsModel {
  const _ShxFontsModel({this.revision = 0, final  List<ShxFontDirectoryModel> directories = const [], this.loadedFamilies = 0, final  List<String> families = const [], final  List<String> missingMainFonts = const [], final  List<String> missingBigFonts = const [], final  List<String> warnings = const [], this.scanning = false, this.drawingPath}): _directories = directories,_families = families,_missingMainFonts = missingMainFonts,_missingBigFonts = missingBigFonts,_warnings = warnings,super._();
  

@override@JsonKey() final  int revision;
 final  List<ShxFontDirectoryModel> _directories;
@override@JsonKey() List<ShxFontDirectoryModel> get directories {
  if (_directories is EqualUnmodifiableListView) return _directories;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_directories);
}

@override@JsonKey() final  int loadedFamilies;
 final  List<String> _families;
@override@JsonKey() List<String> get families {
  if (_families is EqualUnmodifiableListView) return _families;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_families);
}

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

 final  List<String> _warnings;
@override@JsonKey() List<String> get warnings {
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
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ShxFontsModel&&(identical(other.revision, revision) || other.revision == revision)&&const DeepCollectionEquality().equals(other._directories, _directories)&&(identical(other.loadedFamilies, loadedFamilies) || other.loadedFamilies == loadedFamilies)&&const DeepCollectionEquality().equals(other._families, _families)&&const DeepCollectionEquality().equals(other._missingMainFonts, _missingMainFonts)&&const DeepCollectionEquality().equals(other._missingBigFonts, _missingBigFonts)&&const DeepCollectionEquality().equals(other._warnings, _warnings)&&(identical(other.scanning, scanning) || other.scanning == scanning)&&(identical(other.drawingPath, drawingPath) || other.drawingPath == drawingPath));
}


@override
int get hashCode => Object.hash(runtimeType,revision,const DeepCollectionEquality().hash(_directories),loadedFamilies,const DeepCollectionEquality().hash(_families),const DeepCollectionEquality().hash(_missingMainFonts),const DeepCollectionEquality().hash(_missingBigFonts),const DeepCollectionEquality().hash(_warnings),scanning,drawingPath);

@override
String toString() {
  return 'ShxFontsModel(revision: $revision, directories: $directories, loadedFamilies: $loadedFamilies, families: $families, missingMainFonts: $missingMainFonts, missingBigFonts: $missingBigFonts, warnings: $warnings, scanning: $scanning, drawingPath: $drawingPath)';
}


}

/// @nodoc
abstract mixin class _$ShxFontsModelCopyWith<$Res> implements $ShxFontsModelCopyWith<$Res> {
  factory _$ShxFontsModelCopyWith(_ShxFontsModel value, $Res Function(_ShxFontsModel) _then) = __$ShxFontsModelCopyWithImpl;
@override @useResult
$Res call({
 int revision, List<ShxFontDirectoryModel> directories, int loadedFamilies, List<String> families, List<String> missingMainFonts, List<String> missingBigFonts, List<String> warnings, bool scanning, String? drawingPath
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
@override @pragma('vm:prefer-inline') $Res call({Object? revision = null,Object? directories = null,Object? loadedFamilies = null,Object? families = null,Object? missingMainFonts = null,Object? missingBigFonts = null,Object? warnings = null,Object? scanning = null,Object? drawingPath = freezed,}) {
  return _then(_ShxFontsModel(
revision: null == revision ? _self.revision : revision // ignore: cast_nullable_to_non_nullable
as int,directories: null == directories ? _self._directories : directories // ignore: cast_nullable_to_non_nullable
as List<ShxFontDirectoryModel>,loadedFamilies: null == loadedFamilies ? _self.loadedFamilies : loadedFamilies // ignore: cast_nullable_to_non_nullable
as int,families: null == families ? _self._families : families // ignore: cast_nullable_to_non_nullable
as List<String>,missingMainFonts: null == missingMainFonts ? _self._missingMainFonts : missingMainFonts // ignore: cast_nullable_to_non_nullable
as List<String>,missingBigFonts: null == missingBigFonts ? _self._missingBigFonts : missingBigFonts // ignore: cast_nullable_to_non_nullable
as List<String>,warnings: null == warnings ? _self._warnings : warnings // ignore: cast_nullable_to_non_nullable
as List<String>,scanning: null == scanning ? _self.scanning : scanning // ignore: cast_nullable_to_non_nullable
as bool,drawingPath: freezed == drawingPath ? _self.drawingPath : drawingPath // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
