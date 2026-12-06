// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'command.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$InputDecl {

 InputKind get kind; String get name; String? get from; bool get required; Object? get defaultValue; String? get prompt; String get description; List<String> get options; bool get interactive; bool get allowsEmpty;
/// Create a copy of InputDecl
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$InputDeclCopyWith<InputDecl> get copyWith => _$InputDeclCopyWithImpl<InputDecl>(this as InputDecl, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is InputDecl&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.name, name) || other.name == name)&&(identical(other.from, from) || other.from == from)&&(identical(other.required, required) || other.required == required)&&const DeepCollectionEquality().equals(other.defaultValue, defaultValue)&&(identical(other.prompt, prompt) || other.prompt == prompt)&&(identical(other.description, description) || other.description == description)&&const DeepCollectionEquality().equals(other.options, options)&&(identical(other.interactive, interactive) || other.interactive == interactive)&&(identical(other.allowsEmpty, allowsEmpty) || other.allowsEmpty == allowsEmpty));
}


@override
int get hashCode => Object.hash(runtimeType,kind,name,from,required,const DeepCollectionEquality().hash(defaultValue),prompt,description,const DeepCollectionEquality().hash(options),interactive,allowsEmpty);

@override
String toString() {
  return 'InputDecl(kind: $kind, name: $name, from: $from, required: $required, defaultValue: $defaultValue, prompt: $prompt, description: $description, options: $options, interactive: $interactive, allowsEmpty: $allowsEmpty)';
}


}

/// @nodoc
abstract mixin class $InputDeclCopyWith<$Res>  {
  factory $InputDeclCopyWith(InputDecl value, $Res Function(InputDecl) _then) = _$InputDeclCopyWithImpl;
@useResult
$Res call({
 InputKind kind, String name, String? from, bool required, Object? defaultValue, String? prompt, String description, List<String> options, bool interactive, bool allowsEmpty
});




}
/// @nodoc
class _$InputDeclCopyWithImpl<$Res>
    implements $InputDeclCopyWith<$Res> {
  _$InputDeclCopyWithImpl(this._self, this._then);

  final InputDecl _self;
  final $Res Function(InputDecl) _then;

/// Create a copy of InputDecl
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? kind = null,Object? name = null,Object? from = freezed,Object? required = null,Object? defaultValue = freezed,Object? prompt = freezed,Object? description = null,Object? options = null,Object? interactive = null,Object? allowsEmpty = null,}) {
  return _then(_self.copyWith(
kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as InputKind,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,from: freezed == from ? _self.from : from // ignore: cast_nullable_to_non_nullable
as String?,required: null == required ? _self.required : required // ignore: cast_nullable_to_non_nullable
as bool,defaultValue: freezed == defaultValue ? _self.defaultValue : defaultValue ,prompt: freezed == prompt ? _self.prompt : prompt // ignore: cast_nullable_to_non_nullable
as String?,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,options: null == options ? _self.options : options // ignore: cast_nullable_to_non_nullable
as List<String>,interactive: null == interactive ? _self.interactive : interactive // ignore: cast_nullable_to_non_nullable
as bool,allowsEmpty: null == allowsEmpty ? _self.allowsEmpty : allowsEmpty // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [InputDecl].
extension InputDeclPatterns on InputDecl {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _InputDecl value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _InputDecl() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _InputDecl value)  $default,){
final _that = this;
switch (_that) {
case _InputDecl():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _InputDecl value)?  $default,){
final _that = this;
switch (_that) {
case _InputDecl() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( InputKind kind,  String name,  String? from,  bool required,  Object? defaultValue,  String? prompt,  String description,  List<String> options,  bool interactive,  bool allowsEmpty)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _InputDecl() when $default != null:
return $default(_that.kind,_that.name,_that.from,_that.required,_that.defaultValue,_that.prompt,_that.description,_that.options,_that.interactive,_that.allowsEmpty);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( InputKind kind,  String name,  String? from,  bool required,  Object? defaultValue,  String? prompt,  String description,  List<String> options,  bool interactive,  bool allowsEmpty)  $default,) {final _that = this;
switch (_that) {
case _InputDecl():
return $default(_that.kind,_that.name,_that.from,_that.required,_that.defaultValue,_that.prompt,_that.description,_that.options,_that.interactive,_that.allowsEmpty);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( InputKind kind,  String name,  String? from,  bool required,  Object? defaultValue,  String? prompt,  String description,  List<String> options,  bool interactive,  bool allowsEmpty)?  $default,) {final _that = this;
switch (_that) {
case _InputDecl() when $default != null:
return $default(_that.kind,_that.name,_that.from,_that.required,_that.defaultValue,_that.prompt,_that.description,_that.options,_that.interactive,_that.allowsEmpty);case _:
  return null;

}
}

}

/// @nodoc


class _InputDecl implements InputDecl {
  const _InputDecl({required this.kind, required this.name, this.from, this.required = true, this.defaultValue, this.prompt, this.description = '', final  List<String> options = const <String>[], this.interactive = false, this.allowsEmpty = false}): _options = options;
  

@override final  InputKind kind;
@override final  String name;
@override final  String? from;
@override@JsonKey() final  bool required;
@override final  Object? defaultValue;
@override final  String? prompt;
@override@JsonKey() final  String description;
 final  List<String> _options;
@override@JsonKey() List<String> get options {
  if (_options is EqualUnmodifiableListView) return _options;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_options);
}

@override@JsonKey() final  bool interactive;
@override@JsonKey() final  bool allowsEmpty;

/// Create a copy of InputDecl
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$InputDeclCopyWith<_InputDecl> get copyWith => __$InputDeclCopyWithImpl<_InputDecl>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _InputDecl&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.name, name) || other.name == name)&&(identical(other.from, from) || other.from == from)&&(identical(other.required, required) || other.required == required)&&const DeepCollectionEquality().equals(other.defaultValue, defaultValue)&&(identical(other.prompt, prompt) || other.prompt == prompt)&&(identical(other.description, description) || other.description == description)&&const DeepCollectionEquality().equals(other._options, _options)&&(identical(other.interactive, interactive) || other.interactive == interactive)&&(identical(other.allowsEmpty, allowsEmpty) || other.allowsEmpty == allowsEmpty));
}


@override
int get hashCode => Object.hash(runtimeType,kind,name,from,required,const DeepCollectionEquality().hash(defaultValue),prompt,description,const DeepCollectionEquality().hash(_options),interactive,allowsEmpty);

@override
String toString() {
  return 'InputDecl(kind: $kind, name: $name, from: $from, required: $required, defaultValue: $defaultValue, prompt: $prompt, description: $description, options: $options, interactive: $interactive, allowsEmpty: $allowsEmpty)';
}


}

/// @nodoc
abstract mixin class _$InputDeclCopyWith<$Res> implements $InputDeclCopyWith<$Res> {
  factory _$InputDeclCopyWith(_InputDecl value, $Res Function(_InputDecl) _then) = __$InputDeclCopyWithImpl;
@override @useResult
$Res call({
 InputKind kind, String name, String? from, bool required, Object? defaultValue, String? prompt, String description, List<String> options, bool interactive, bool allowsEmpty
});




}
/// @nodoc
class __$InputDeclCopyWithImpl<$Res>
    implements _$InputDeclCopyWith<$Res> {
  __$InputDeclCopyWithImpl(this._self, this._then);

  final _InputDecl _self;
  final $Res Function(_InputDecl) _then;

/// Create a copy of InputDecl
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? kind = null,Object? name = null,Object? from = freezed,Object? required = null,Object? defaultValue = freezed,Object? prompt = freezed,Object? description = null,Object? options = null,Object? interactive = null,Object? allowsEmpty = null,}) {
  return _then(_InputDecl(
kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as InputKind,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,from: freezed == from ? _self.from : from // ignore: cast_nullable_to_non_nullable
as String?,required: null == required ? _self.required : required // ignore: cast_nullable_to_non_nullable
as bool,defaultValue: freezed == defaultValue ? _self.defaultValue : defaultValue ,prompt: freezed == prompt ? _self.prompt : prompt // ignore: cast_nullable_to_non_nullable
as String?,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,options: null == options ? _self._options : options // ignore: cast_nullable_to_non_nullable
as List<String>,interactive: null == interactive ? _self.interactive : interactive // ignore: cast_nullable_to_non_nullable
as bool,allowsEmpty: null == allowsEmpty ? _self.allowsEmpty : allowsEmpty // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc
mixin _$CommandSpec {

 String get id; String get title; List<InputDecl> get inputs; String get category; String get description; List<String> get aliases;
/// Create a copy of CommandSpec
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommandSpecCopyWith<CommandSpec> get copyWith => _$CommandSpecCopyWithImpl<CommandSpec>(this as CommandSpec, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CommandSpec&&(identical(other.id, id) || other.id == id)&&(identical(other.title, title) || other.title == title)&&const DeepCollectionEquality().equals(other.inputs, inputs)&&(identical(other.category, category) || other.category == category)&&(identical(other.description, description) || other.description == description)&&const DeepCollectionEquality().equals(other.aliases, aliases));
}


@override
int get hashCode => Object.hash(runtimeType,id,title,const DeepCollectionEquality().hash(inputs),category,description,const DeepCollectionEquality().hash(aliases));

@override
String toString() {
  return 'CommandSpec(id: $id, title: $title, inputs: $inputs, category: $category, description: $description, aliases: $aliases)';
}


}

/// @nodoc
abstract mixin class $CommandSpecCopyWith<$Res>  {
  factory $CommandSpecCopyWith(CommandSpec value, $Res Function(CommandSpec) _then) = _$CommandSpecCopyWithImpl;
@useResult
$Res call({
 String id, String title, List<InputDecl> inputs, String category, String description, List<String> aliases
});




}
/// @nodoc
class _$CommandSpecCopyWithImpl<$Res>
    implements $CommandSpecCopyWith<$Res> {
  _$CommandSpecCopyWithImpl(this._self, this._then);

  final CommandSpec _self;
  final $Res Function(CommandSpec) _then;

/// Create a copy of CommandSpec
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? title = null,Object? inputs = null,Object? category = null,Object? description = null,Object? aliases = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,inputs: null == inputs ? _self.inputs : inputs // ignore: cast_nullable_to_non_nullable
as List<InputDecl>,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,aliases: null == aliases ? _self.aliases : aliases // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}

}


/// Adds pattern-matching-related methods to [CommandSpec].
extension CommandSpecPatterns on CommandSpec {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CommandSpec value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CommandSpec() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CommandSpec value)  $default,){
final _that = this;
switch (_that) {
case _CommandSpec():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CommandSpec value)?  $default,){
final _that = this;
switch (_that) {
case _CommandSpec() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String title,  List<InputDecl> inputs,  String category,  String description,  List<String> aliases)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CommandSpec() when $default != null:
return $default(_that.id,_that.title,_that.inputs,_that.category,_that.description,_that.aliases);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String title,  List<InputDecl> inputs,  String category,  String description,  List<String> aliases)  $default,) {final _that = this;
switch (_that) {
case _CommandSpec():
return $default(_that.id,_that.title,_that.inputs,_that.category,_that.description,_that.aliases);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String title,  List<InputDecl> inputs,  String category,  String description,  List<String> aliases)?  $default,) {final _that = this;
switch (_that) {
case _CommandSpec() when $default != null:
return $default(_that.id,_that.title,_that.inputs,_that.category,_that.description,_that.aliases);case _:
  return null;

}
}

}

/// @nodoc


class _CommandSpec implements CommandSpec {
  const _CommandSpec({required this.id, required this.title, final  List<InputDecl> inputs = const <InputDecl>[], this.category = '', this.description = '', final  List<String> aliases = const <String>[]}): _inputs = inputs,_aliases = aliases;
  

@override final  String id;
@override final  String title;
 final  List<InputDecl> _inputs;
@override@JsonKey() List<InputDecl> get inputs {
  if (_inputs is EqualUnmodifiableListView) return _inputs;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_inputs);
}

@override@JsonKey() final  String category;
@override@JsonKey() final  String description;
 final  List<String> _aliases;
@override@JsonKey() List<String> get aliases {
  if (_aliases is EqualUnmodifiableListView) return _aliases;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_aliases);
}


/// Create a copy of CommandSpec
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CommandSpecCopyWith<_CommandSpec> get copyWith => __$CommandSpecCopyWithImpl<_CommandSpec>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _CommandSpec&&(identical(other.id, id) || other.id == id)&&(identical(other.title, title) || other.title == title)&&const DeepCollectionEquality().equals(other._inputs, _inputs)&&(identical(other.category, category) || other.category == category)&&(identical(other.description, description) || other.description == description)&&const DeepCollectionEquality().equals(other._aliases, _aliases));
}


@override
int get hashCode => Object.hash(runtimeType,id,title,const DeepCollectionEquality().hash(_inputs),category,description,const DeepCollectionEquality().hash(_aliases));

@override
String toString() {
  return 'CommandSpec(id: $id, title: $title, inputs: $inputs, category: $category, description: $description, aliases: $aliases)';
}


}

/// @nodoc
abstract mixin class _$CommandSpecCopyWith<$Res> implements $CommandSpecCopyWith<$Res> {
  factory _$CommandSpecCopyWith(_CommandSpec value, $Res Function(_CommandSpec) _then) = __$CommandSpecCopyWithImpl;
@override @useResult
$Res call({
 String id, String title, List<InputDecl> inputs, String category, String description, List<String> aliases
});




}
/// @nodoc
class __$CommandSpecCopyWithImpl<$Res>
    implements _$CommandSpecCopyWith<$Res> {
  __$CommandSpecCopyWithImpl(this._self, this._then);

  final _CommandSpec _self;
  final $Res Function(_CommandSpec) _then;

/// Create a copy of CommandSpec
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? title = null,Object? inputs = null,Object? category = null,Object? description = null,Object? aliases = null,}) {
  return _then(_CommandSpec(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,inputs: null == inputs ? _self._inputs : inputs // ignore: cast_nullable_to_non_nullable
as List<InputDecl>,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,aliases: null == aliases ? _self._aliases : aliases // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}

// dart format on
