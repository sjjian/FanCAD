part of 'command_input.dart';

/// Waits for a real number.
class NumberInputSpec extends InputSpec<double> {
  const NumberInputSpec({
    super.name,
    super.prompt,
    super.type = ParamType.number,
    super.description,
    super.required,
    super.emptyPolicy,
    super.presentation,
    super.validator,
    super.paramTypes = const {ParamType.number, ParamType.distance},
    super.defaultValue,
    this.min,
    this.max,
  });

  /// One number prompt for [message], with the usual default handling.
  NumberInputSpec.prompt(
    String message, {
    String? name,
    double? defaultValue,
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
  Map<String, Object?> get _schemaFields => {
    'type': 'number',
    if (min != null) 'minimum': min,
    if (max != null) 'maximum': max,
  };
}
