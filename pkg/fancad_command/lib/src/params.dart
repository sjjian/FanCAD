import 'package:fancad_core/fancad_core.dart' show ChangeSource;
import 'package:freezed_annotation/freezed_annotation.dart';

part 'params.freezed.dart';

/// The decoded parameters for one command call.
///
/// Only declared values are here. A caller builds these before execution;
/// the command never collects or mutates them.
@freezed
abstract class CommandParams with _$CommandParams {
  const CommandParams._();

  const factory CommandParams({
    @Default(<String, Object?>{}) Map<String, Object?> values,
    @Default(ChangeSource.user) ChangeSource source,
    @Default(false) bool interactive,
  }) = _CommandParams;

  T? value<T>(String name) => values[name] as T?;

  bool has(String name) => values.containsKey(name);

  CommandParams withValue(String name, Object? value) =>
      copyWith(values: {...values, name: value});

  @override
  String toString() => 'CommandParams(${values.length} value(s))';
}
