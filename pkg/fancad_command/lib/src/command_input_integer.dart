part of 'command_input.dart';

/// Waits for a whole number.
class IntegerInputSpec extends InputSpec<int> {
  const IntegerInputSpec({
    super.name,
    super.prompt,
    super.type = ParamType.integer,
    super.description,
    super.required,
    super.emptyPolicy,
    super.presentation,
    super.validator,
    super.paramTypes = const {ParamType.integer, ParamType.number},
    super.defaultValue,
    this.min,
    this.max,
  });

  /// One integer prompt for [message], with the usual default handling.
  IntegerInputSpec.prompt(
    String message, {
    String? name,
    int? defaultValue,
    num? min,
    num? max,
  }) : this(
         name: name,
         presentation: _prompt(message, defaultLabel: defaultValue?.toString()),
         defaultValue: defaultValue,
         emptyPolicy: defaultValue == null
             ? InputEmptyPolicy.invalid
             : InputEmptyPolicy.acceptDefault,
         min: min,
         max: max,
       );

  @override
  final num? min;

  @override
  final num? max;
  @override
  Map<String, Object?> get _schemaFields => {'type': 'integer'};
}
