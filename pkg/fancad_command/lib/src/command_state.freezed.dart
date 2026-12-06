// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'command_state.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$CommandPromptView {

 String get message; List<String> get keywords; bool get allowEmpty;/// The prompt can be ended with no value, as when a continuous point
/// command is finished without supplying another point.
 bool get allowFinish; CommandPromptKind get kind;
/// Create a copy of CommandPromptView
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommandPromptViewCopyWith<CommandPromptView> get copyWith => _$CommandPromptViewCopyWithImpl<CommandPromptView>(this as CommandPromptView, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CommandPromptView&&(identical(other.message, message) || other.message == message)&&const DeepCollectionEquality().equals(other.keywords, keywords)&&(identical(other.allowEmpty, allowEmpty) || other.allowEmpty == allowEmpty)&&(identical(other.allowFinish, allowFinish) || other.allowFinish == allowFinish)&&(identical(other.kind, kind) || other.kind == kind));
}


@override
int get hashCode => Object.hash(runtimeType,message,const DeepCollectionEquality().hash(keywords),allowEmpty,allowFinish,kind);

@override
String toString() {
  return 'CommandPromptView(message: $message, keywords: $keywords, allowEmpty: $allowEmpty, allowFinish: $allowFinish, kind: $kind)';
}


}

/// @nodoc
abstract mixin class $CommandPromptViewCopyWith<$Res>  {
  factory $CommandPromptViewCopyWith(CommandPromptView value, $Res Function(CommandPromptView) _then) = _$CommandPromptViewCopyWithImpl;
@useResult
$Res call({
 String message, List<String> keywords, bool allowEmpty, bool allowFinish, CommandPromptKind kind
});




}
/// @nodoc
class _$CommandPromptViewCopyWithImpl<$Res>
    implements $CommandPromptViewCopyWith<$Res> {
  _$CommandPromptViewCopyWithImpl(this._self, this._then);

  final CommandPromptView _self;
  final $Res Function(CommandPromptView) _then;

/// Create a copy of CommandPromptView
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? message = null,Object? keywords = null,Object? allowEmpty = null,Object? allowFinish = null,Object? kind = null,}) {
  return _then(_self.copyWith(
message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,keywords: null == keywords ? _self.keywords : keywords // ignore: cast_nullable_to_non_nullable
as List<String>,allowEmpty: null == allowEmpty ? _self.allowEmpty : allowEmpty // ignore: cast_nullable_to_non_nullable
as bool,allowFinish: null == allowFinish ? _self.allowFinish : allowFinish // ignore: cast_nullable_to_non_nullable
as bool,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as CommandPromptKind,
  ));
}

}


/// Adds pattern-matching-related methods to [CommandPromptView].
extension CommandPromptViewPatterns on CommandPromptView {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CommandPromptView value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CommandPromptView() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CommandPromptView value)  $default,){
final _that = this;
switch (_that) {
case _CommandPromptView():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CommandPromptView value)?  $default,){
final _that = this;
switch (_that) {
case _CommandPromptView() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String message,  List<String> keywords,  bool allowEmpty,  bool allowFinish,  CommandPromptKind kind)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CommandPromptView() when $default != null:
return $default(_that.message,_that.keywords,_that.allowEmpty,_that.allowFinish,_that.kind);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String message,  List<String> keywords,  bool allowEmpty,  bool allowFinish,  CommandPromptKind kind)  $default,) {final _that = this;
switch (_that) {
case _CommandPromptView():
return $default(_that.message,_that.keywords,_that.allowEmpty,_that.allowFinish,_that.kind);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String message,  List<String> keywords,  bool allowEmpty,  bool allowFinish,  CommandPromptKind kind)?  $default,) {final _that = this;
switch (_that) {
case _CommandPromptView() when $default != null:
return $default(_that.message,_that.keywords,_that.allowEmpty,_that.allowFinish,_that.kind);case _:
  return null;

}
}

}

/// @nodoc


class _CommandPromptView implements CommandPromptView {
  const _CommandPromptView({required this.message, final  List<String> keywords = const <String>[], this.allowEmpty = false, this.allowFinish = false, this.kind = CommandPromptKind.point}): _keywords = keywords;
  

@override final  String message;
 final  List<String> _keywords;
@override@JsonKey() List<String> get keywords {
  if (_keywords is EqualUnmodifiableListView) return _keywords;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_keywords);
}

@override@JsonKey() final  bool allowEmpty;
/// The prompt can be ended with no value, as when a continuous point
/// command is finished without supplying another point.
@override@JsonKey() final  bool allowFinish;
@override@JsonKey() final  CommandPromptKind kind;

/// Create a copy of CommandPromptView
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CommandPromptViewCopyWith<_CommandPromptView> get copyWith => __$CommandPromptViewCopyWithImpl<_CommandPromptView>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _CommandPromptView&&(identical(other.message, message) || other.message == message)&&const DeepCollectionEquality().equals(other._keywords, _keywords)&&(identical(other.allowEmpty, allowEmpty) || other.allowEmpty == allowEmpty)&&(identical(other.allowFinish, allowFinish) || other.allowFinish == allowFinish)&&(identical(other.kind, kind) || other.kind == kind));
}


@override
int get hashCode => Object.hash(runtimeType,message,const DeepCollectionEquality().hash(_keywords),allowEmpty,allowFinish,kind);

@override
String toString() {
  return 'CommandPromptView(message: $message, keywords: $keywords, allowEmpty: $allowEmpty, allowFinish: $allowFinish, kind: $kind)';
}


}

/// @nodoc
abstract mixin class _$CommandPromptViewCopyWith<$Res> implements $CommandPromptViewCopyWith<$Res> {
  factory _$CommandPromptViewCopyWith(_CommandPromptView value, $Res Function(_CommandPromptView) _then) = __$CommandPromptViewCopyWithImpl;
@override @useResult
$Res call({
 String message, List<String> keywords, bool allowEmpty, bool allowFinish, CommandPromptKind kind
});




}
/// @nodoc
class __$CommandPromptViewCopyWithImpl<$Res>
    implements _$CommandPromptViewCopyWith<$Res> {
  __$CommandPromptViewCopyWithImpl(this._self, this._then);

  final _CommandPromptView _self;
  final $Res Function(_CommandPromptView) _then;

/// Create a copy of CommandPromptView
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? message = null,Object? keywords = null,Object? allowEmpty = null,Object? allowFinish = null,Object? kind = null,}) {
  return _then(_CommandPromptView(
message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,keywords: null == keywords ? _self._keywords : keywords // ignore: cast_nullable_to_non_nullable
as List<String>,allowEmpty: null == allowEmpty ? _self.allowEmpty : allowEmpty // ignore: cast_nullable_to_non_nullable
as bool,allowFinish: null == allowFinish ? _self.allowFinish : allowFinish // ignore: cast_nullable_to_non_nullable
as bool,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as CommandPromptKind,
  ));
}


}

/// @nodoc
mixin _$CommandInputView {

 String get text; String? get error; bool get canAccept; bool get hasCandidateSource; List<InputCandidate> get candidates; bool get candidatesOpen; int get highlighted; bool get allowFreeText; String? get emptyLabel;
/// Create a copy of CommandInputView
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommandInputViewCopyWith<CommandInputView> get copyWith => _$CommandInputViewCopyWithImpl<CommandInputView>(this as CommandInputView, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CommandInputView&&(identical(other.text, text) || other.text == text)&&(identical(other.error, error) || other.error == error)&&(identical(other.canAccept, canAccept) || other.canAccept == canAccept)&&(identical(other.hasCandidateSource, hasCandidateSource) || other.hasCandidateSource == hasCandidateSource)&&const DeepCollectionEquality().equals(other.candidates, candidates)&&(identical(other.candidatesOpen, candidatesOpen) || other.candidatesOpen == candidatesOpen)&&(identical(other.highlighted, highlighted) || other.highlighted == highlighted)&&(identical(other.allowFreeText, allowFreeText) || other.allowFreeText == allowFreeText)&&(identical(other.emptyLabel, emptyLabel) || other.emptyLabel == emptyLabel));
}


@override
int get hashCode => Object.hash(runtimeType,text,error,canAccept,hasCandidateSource,const DeepCollectionEquality().hash(candidates),candidatesOpen,highlighted,allowFreeText,emptyLabel);

@override
String toString() {
  return 'CommandInputView(text: $text, error: $error, canAccept: $canAccept, hasCandidateSource: $hasCandidateSource, candidates: $candidates, candidatesOpen: $candidatesOpen, highlighted: $highlighted, allowFreeText: $allowFreeText, emptyLabel: $emptyLabel)';
}


}

/// @nodoc
abstract mixin class $CommandInputViewCopyWith<$Res>  {
  factory $CommandInputViewCopyWith(CommandInputView value, $Res Function(CommandInputView) _then) = _$CommandInputViewCopyWithImpl;
@useResult
$Res call({
 String text, String? error, bool canAccept, bool hasCandidateSource, List<InputCandidate> candidates, bool candidatesOpen, int highlighted, bool allowFreeText, String? emptyLabel
});




}
/// @nodoc
class _$CommandInputViewCopyWithImpl<$Res>
    implements $CommandInputViewCopyWith<$Res> {
  _$CommandInputViewCopyWithImpl(this._self, this._then);

  final CommandInputView _self;
  final $Res Function(CommandInputView) _then;

/// Create a copy of CommandInputView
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


/// Adds pattern-matching-related methods to [CommandInputView].
extension CommandInputViewPatterns on CommandInputView {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CommandInputView value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CommandInputView() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CommandInputView value)  $default,){
final _that = this;
switch (_that) {
case _CommandInputView():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CommandInputView value)?  $default,){
final _that = this;
switch (_that) {
case _CommandInputView() when $default != null:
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
case _CommandInputView() when $default != null:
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
case _CommandInputView():
return $default(_that.text,_that.error,_that.canAccept,_that.hasCandidateSource,_that.candidates,_that.candidatesOpen,_that.highlighted,_that.allowFreeText,_that.emptyLabel);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String text,  String? error,  bool canAccept,  bool hasCandidateSource,  List<InputCandidate> candidates,  bool candidatesOpen,  int highlighted,  bool allowFreeText,  String? emptyLabel)?  $default,) {final _that = this;
switch (_that) {
case _CommandInputView() when $default != null:
return $default(_that.text,_that.error,_that.canAccept,_that.hasCandidateSource,_that.candidates,_that.candidatesOpen,_that.highlighted,_that.allowFreeText,_that.emptyLabel);case _:
  return null;

}
}

}

/// @nodoc


class _CommandInputView extends CommandInputView {
  const _CommandInputView({this.text = '', this.error, this.canAccept = false, this.hasCandidateSource = false, final  List<InputCandidate> candidates = const <InputCandidate>[], this.candidatesOpen = false, this.highlighted = 0, this.allowFreeText = true, this.emptyLabel}): _candidates = candidates,super._();
  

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

/// Create a copy of CommandInputView
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CommandInputViewCopyWith<_CommandInputView> get copyWith => __$CommandInputViewCopyWithImpl<_CommandInputView>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _CommandInputView&&(identical(other.text, text) || other.text == text)&&(identical(other.error, error) || other.error == error)&&(identical(other.canAccept, canAccept) || other.canAccept == canAccept)&&(identical(other.hasCandidateSource, hasCandidateSource) || other.hasCandidateSource == hasCandidateSource)&&const DeepCollectionEquality().equals(other._candidates, _candidates)&&(identical(other.candidatesOpen, candidatesOpen) || other.candidatesOpen == candidatesOpen)&&(identical(other.highlighted, highlighted) || other.highlighted == highlighted)&&(identical(other.allowFreeText, allowFreeText) || other.allowFreeText == allowFreeText)&&(identical(other.emptyLabel, emptyLabel) || other.emptyLabel == emptyLabel));
}


@override
int get hashCode => Object.hash(runtimeType,text,error,canAccept,hasCandidateSource,const DeepCollectionEquality().hash(_candidates),candidatesOpen,highlighted,allowFreeText,emptyLabel);

@override
String toString() {
  return 'CommandInputView(text: $text, error: $error, canAccept: $canAccept, hasCandidateSource: $hasCandidateSource, candidates: $candidates, candidatesOpen: $candidatesOpen, highlighted: $highlighted, allowFreeText: $allowFreeText, emptyLabel: $emptyLabel)';
}


}

/// @nodoc
abstract mixin class _$CommandInputViewCopyWith<$Res> implements $CommandInputViewCopyWith<$Res> {
  factory _$CommandInputViewCopyWith(_CommandInputView value, $Res Function(_CommandInputView) _then) = __$CommandInputViewCopyWithImpl;
@override @useResult
$Res call({
 String text, String? error, bool canAccept, bool hasCandidateSource, List<InputCandidate> candidates, bool candidatesOpen, int highlighted, bool allowFreeText, String? emptyLabel
});




}
/// @nodoc
class __$CommandInputViewCopyWithImpl<$Res>
    implements _$CommandInputViewCopyWith<$Res> {
  __$CommandInputViewCopyWithImpl(this._self, this._then);

  final _CommandInputView _self;
  final $Res Function(_CommandInputView) _then;

/// Create a copy of CommandInputView
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? text = null,Object? error = freezed,Object? canAccept = null,Object? hasCandidateSource = null,Object? candidates = null,Object? candidatesOpen = null,Object? highlighted = null,Object? allowFreeText = null,Object? emptyLabel = freezed,}) {
  return _then(_CommandInputView(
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

/// @nodoc
mixin _$CommandSelectionView {

 int get count; int get minCount; bool get canAccept;
/// Create a copy of CommandSelectionView
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommandSelectionViewCopyWith<CommandSelectionView> get copyWith => _$CommandSelectionViewCopyWithImpl<CommandSelectionView>(this as CommandSelectionView, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CommandSelectionView&&(identical(other.count, count) || other.count == count)&&(identical(other.minCount, minCount) || other.minCount == minCount)&&(identical(other.canAccept, canAccept) || other.canAccept == canAccept));
}


@override
int get hashCode => Object.hash(runtimeType,count,minCount,canAccept);

@override
String toString() {
  return 'CommandSelectionView(count: $count, minCount: $minCount, canAccept: $canAccept)';
}


}

/// @nodoc
abstract mixin class $CommandSelectionViewCopyWith<$Res>  {
  factory $CommandSelectionViewCopyWith(CommandSelectionView value, $Res Function(CommandSelectionView) _then) = _$CommandSelectionViewCopyWithImpl;
@useResult
$Res call({
 int count, int minCount, bool canAccept
});




}
/// @nodoc
class _$CommandSelectionViewCopyWithImpl<$Res>
    implements $CommandSelectionViewCopyWith<$Res> {
  _$CommandSelectionViewCopyWithImpl(this._self, this._then);

  final CommandSelectionView _self;
  final $Res Function(CommandSelectionView) _then;

/// Create a copy of CommandSelectionView
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? count = null,Object? minCount = null,Object? canAccept = null,}) {
  return _then(_self.copyWith(
count: null == count ? _self.count : count // ignore: cast_nullable_to_non_nullable
as int,minCount: null == minCount ? _self.minCount : minCount // ignore: cast_nullable_to_non_nullable
as int,canAccept: null == canAccept ? _self.canAccept : canAccept // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [CommandSelectionView].
extension CommandSelectionViewPatterns on CommandSelectionView {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CommandSelectionView value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CommandSelectionView() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CommandSelectionView value)  $default,){
final _that = this;
switch (_that) {
case _CommandSelectionView():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CommandSelectionView value)?  $default,){
final _that = this;
switch (_that) {
case _CommandSelectionView() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int count,  int minCount,  bool canAccept)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CommandSelectionView() when $default != null:
return $default(_that.count,_that.minCount,_that.canAccept);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int count,  int minCount,  bool canAccept)  $default,) {final _that = this;
switch (_that) {
case _CommandSelectionView():
return $default(_that.count,_that.minCount,_that.canAccept);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int count,  int minCount,  bool canAccept)?  $default,) {final _that = this;
switch (_that) {
case _CommandSelectionView() when $default != null:
return $default(_that.count,_that.minCount,_that.canAccept);case _:
  return null;

}
}

}

/// @nodoc


class _CommandSelectionView implements CommandSelectionView {
  const _CommandSelectionView({required this.count, this.minCount = 1, this.canAccept = false});
  

@override final  int count;
@override@JsonKey() final  int minCount;
@override@JsonKey() final  bool canAccept;

/// Create a copy of CommandSelectionView
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CommandSelectionViewCopyWith<_CommandSelectionView> get copyWith => __$CommandSelectionViewCopyWithImpl<_CommandSelectionView>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _CommandSelectionView&&(identical(other.count, count) || other.count == count)&&(identical(other.minCount, minCount) || other.minCount == minCount)&&(identical(other.canAccept, canAccept) || other.canAccept == canAccept));
}


@override
int get hashCode => Object.hash(runtimeType,count,minCount,canAccept);

@override
String toString() {
  return 'CommandSelectionView(count: $count, minCount: $minCount, canAccept: $canAccept)';
}


}

/// @nodoc
abstract mixin class _$CommandSelectionViewCopyWith<$Res> implements $CommandSelectionViewCopyWith<$Res> {
  factory _$CommandSelectionViewCopyWith(_CommandSelectionView value, $Res Function(_CommandSelectionView) _then) = __$CommandSelectionViewCopyWithImpl;
@override @useResult
$Res call({
 int count, int minCount, bool canAccept
});




}
/// @nodoc
class __$CommandSelectionViewCopyWithImpl<$Res>
    implements _$CommandSelectionViewCopyWith<$Res> {
  __$CommandSelectionViewCopyWithImpl(this._self, this._then);

  final _CommandSelectionView _self;
  final $Res Function(_CommandSelectionView) _then;

/// Create a copy of CommandSelectionView
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? count = null,Object? minCount = null,Object? canAccept = null,}) {
  return _then(_CommandSelectionView(
count: null == count ? _self.count : count // ignore: cast_nullable_to_non_nullable
as int,minCount: null == minCount ? _self.minCount : minCount // ignore: cast_nullable_to_non_nullable
as int,canAccept: null == canAccept ? _self.canAccept : canAccept // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc
mixin _$CommandState {





@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CommandState);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'CommandState()';
}


}

/// @nodoc
class $CommandStateCopyWith<$Res>  {
$CommandStateCopyWith(CommandState _, $Res Function(CommandState) __);
}


/// Adds pattern-matching-related methods to [CommandState].
extension CommandStatePatterns on CommandState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( CommandIdle value)?  idle,TResult Function( CommandRunning value)?  running,required TResult orElse(),}){
final _that = this;
switch (_that) {
case CommandIdle() when idle != null:
return idle(_that);case CommandRunning() when running != null:
return running(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( CommandIdle value)  idle,required TResult Function( CommandRunning value)  running,}){
final _that = this;
switch (_that) {
case CommandIdle():
return idle(_that);case CommandRunning():
return running(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( CommandIdle value)?  idle,TResult? Function( CommandRunning value)?  running,}){
final _that = this;
switch (_that) {
case CommandIdle() when idle != null:
return idle(_that);case CommandRunning() when running != null:
return running(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( String? lastCommandId)?  idle,TResult Function( String commandId,  String title,  ChangeSource source,  CommandPromptView? prompt,  CommandInputView? input,  CommandSelectionView? selection,  String? status)?  running,required TResult orElse(),}) {final _that = this;
switch (_that) {
case CommandIdle() when idle != null:
return idle(_that.lastCommandId);case CommandRunning() when running != null:
return running(_that.commandId,_that.title,_that.source,_that.prompt,_that.input,_that.selection,_that.status);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( String? lastCommandId)  idle,required TResult Function( String commandId,  String title,  ChangeSource source,  CommandPromptView? prompt,  CommandInputView? input,  CommandSelectionView? selection,  String? status)  running,}) {final _that = this;
switch (_that) {
case CommandIdle():
return idle(_that.lastCommandId);case CommandRunning():
return running(_that.commandId,_that.title,_that.source,_that.prompt,_that.input,_that.selection,_that.status);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( String? lastCommandId)?  idle,TResult? Function( String commandId,  String title,  ChangeSource source,  CommandPromptView? prompt,  CommandInputView? input,  CommandSelectionView? selection,  String? status)?  running,}) {final _that = this;
switch (_that) {
case CommandIdle() when idle != null:
return idle(_that.lastCommandId);case CommandRunning() when running != null:
return running(_that.commandId,_that.title,_that.source,_that.prompt,_that.input,_that.selection,_that.status);case _:
  return null;

}
}

}

/// @nodoc


class CommandIdle implements CommandState {
  const CommandIdle({this.lastCommandId});
  

 final  String? lastCommandId;

/// Create a copy of CommandState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommandIdleCopyWith<CommandIdle> get copyWith => _$CommandIdleCopyWithImpl<CommandIdle>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CommandIdle&&(identical(other.lastCommandId, lastCommandId) || other.lastCommandId == lastCommandId));
}


@override
int get hashCode => Object.hash(runtimeType,lastCommandId);

@override
String toString() {
  return 'CommandState.idle(lastCommandId: $lastCommandId)';
}


}

/// @nodoc
abstract mixin class $CommandIdleCopyWith<$Res> implements $CommandStateCopyWith<$Res> {
  factory $CommandIdleCopyWith(CommandIdle value, $Res Function(CommandIdle) _then) = _$CommandIdleCopyWithImpl;
@useResult
$Res call({
 String? lastCommandId
});




}
/// @nodoc
class _$CommandIdleCopyWithImpl<$Res>
    implements $CommandIdleCopyWith<$Res> {
  _$CommandIdleCopyWithImpl(this._self, this._then);

  final CommandIdle _self;
  final $Res Function(CommandIdle) _then;

/// Create a copy of CommandState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? lastCommandId = freezed,}) {
  return _then(CommandIdle(
lastCommandId: freezed == lastCommandId ? _self.lastCommandId : lastCommandId // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc


class CommandRunning implements CommandState {
  const CommandRunning({required this.commandId, required this.title, required this.source, this.prompt, this.input, this.selection, this.status});
  

 final  String commandId;
 final  String title;
 final  ChangeSource source;
 final  CommandPromptView? prompt;
 final  CommandInputView? input;
 final  CommandSelectionView? selection;
 final  String? status;

/// Create a copy of CommandState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommandRunningCopyWith<CommandRunning> get copyWith => _$CommandRunningCopyWithImpl<CommandRunning>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CommandRunning&&(identical(other.commandId, commandId) || other.commandId == commandId)&&(identical(other.title, title) || other.title == title)&&(identical(other.source, source) || other.source == source)&&(identical(other.prompt, prompt) || other.prompt == prompt)&&(identical(other.input, input) || other.input == input)&&(identical(other.selection, selection) || other.selection == selection)&&(identical(other.status, status) || other.status == status));
}


@override
int get hashCode => Object.hash(runtimeType,commandId,title,source,prompt,input,selection,status);

@override
String toString() {
  return 'CommandState.running(commandId: $commandId, title: $title, source: $source, prompt: $prompt, input: $input, selection: $selection, status: $status)';
}


}

/// @nodoc
abstract mixin class $CommandRunningCopyWith<$Res> implements $CommandStateCopyWith<$Res> {
  factory $CommandRunningCopyWith(CommandRunning value, $Res Function(CommandRunning) _then) = _$CommandRunningCopyWithImpl;
@useResult
$Res call({
 String commandId, String title, ChangeSource source, CommandPromptView? prompt, CommandInputView? input, CommandSelectionView? selection, String? status
});


$CommandPromptViewCopyWith<$Res>? get prompt;$CommandInputViewCopyWith<$Res>? get input;$CommandSelectionViewCopyWith<$Res>? get selection;

}
/// @nodoc
class _$CommandRunningCopyWithImpl<$Res>
    implements $CommandRunningCopyWith<$Res> {
  _$CommandRunningCopyWithImpl(this._self, this._then);

  final CommandRunning _self;
  final $Res Function(CommandRunning) _then;

/// Create a copy of CommandState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? commandId = null,Object? title = null,Object? source = null,Object? prompt = freezed,Object? input = freezed,Object? selection = freezed,Object? status = freezed,}) {
  return _then(CommandRunning(
commandId: null == commandId ? _self.commandId : commandId // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,source: null == source ? _self.source : source // ignore: cast_nullable_to_non_nullable
as ChangeSource,prompt: freezed == prompt ? _self.prompt : prompt // ignore: cast_nullable_to_non_nullable
as CommandPromptView?,input: freezed == input ? _self.input : input // ignore: cast_nullable_to_non_nullable
as CommandInputView?,selection: freezed == selection ? _self.selection : selection // ignore: cast_nullable_to_non_nullable
as CommandSelectionView?,status: freezed == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

/// Create a copy of CommandState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$CommandPromptViewCopyWith<$Res>? get prompt {
    if (_self.prompt == null) {
    return null;
  }

  return $CommandPromptViewCopyWith<$Res>(_self.prompt!, (value) {
    return _then(_self.copyWith(prompt: value));
  });
}/// Create a copy of CommandState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$CommandInputViewCopyWith<$Res>? get input {
    if (_self.input == null) {
    return null;
  }

  return $CommandInputViewCopyWith<$Res>(_self.input!, (value) {
    return _then(_self.copyWith(input: value));
  });
}/// Create a copy of CommandState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$CommandSelectionViewCopyWith<$Res>? get selection {
    if (_self.selection == null) {
    return null;
  }

  return $CommandSelectionViewCopyWith<$Res>(_self.selection!, (value) {
    return _then(_self.copyWith(selection: value));
  });
}
}

// dart format on
