part of 'command_input.dart';

/// Waits for one of [options].
class KeywordInputSpec extends InputSpec<String> {
  const KeywordInputSpec({
    String? name,
    String? prompt,
    ParamType type = ParamType.choice,
    String description = '',
    bool required = true,
    InputEmptyPolicy emptyPolicy = InputEmptyPolicy.invalid,
    InputPresentation? presentation,
    InputValidator<String>? validator,
    Set<ParamType> paramTypes = const {ParamType.choice, ParamType.text},
    required this.options,
    String? defaultOption,
  }) : super(
         name: name,
         prompt: prompt,
         type: type,
         description: description,
         required: required,
         emptyPolicy: emptyPolicy,
         presentation: presentation,
         validator: validator,
         paramTypes: paramTypes,
         defaultValue: defaultOption,
       );

  /// One keyword prompt for [message] offering [options].
  KeywordInputSpec.prompt(
    String message,
    List<String> options, {
    String? name,
    String? defaultOption,
  }) : this(
         name: name,
         presentation: _prompt(
           message,
           options: options,
           defaultLabel: defaultOption,
         ),
         options: options,
         defaultOption: defaultOption,
         emptyPolicy: defaultOption == null
             ? InputEmptyPolicy.invalid
             : InputEmptyPolicy.acceptDefault,
       );

  final List<String> options;

  String? get defaultOption => defaultValue;

  @override
  List<String> get schemaOptions => options;

  @override
  Map<String, Object?> get _schemaFields => {
    'type': 'string',
    if (type == ParamType.choice) 'enum': schemaOptions,
  };
}
