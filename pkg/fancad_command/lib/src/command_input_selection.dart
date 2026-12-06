part of 'command_input.dart';

/// Waits for one or more selected entities.
class SelectionInputSpec extends InputSpec<List<int>> {
  const SelectionInputSpec({
    super.name,
    super.prompt,
    super.type = ParamType.selection,
    super.description,
    super.required,
    super.emptyPolicy,
    super.presentation,
    super.validator,
    super.paramTypes = const {ParamType.selection, ParamType.entity},
    super.defaultValue,
    this.mode = SelectionMode.multiple,
    this.minCount = 1,
    this.initial = SelectionInitial.keep,
    this.filter,
    this.useExistingSelection = true,
    this.autoAcceptSingleOnChange = true,
  });

  /// One pick prompt for [message].
  SelectionInputSpec.prompt(
    String message, {
    String? name,
    bool useExistingSelection = true,
    bool single = false,
  }) : this(
         name: name,
         presentation: _prompt(message),
         mode: single ? SelectionMode.single : SelectionMode.multiple,
         initial: useExistingSelection
             ? SelectionInitial.keep
             : SelectionInitial.clear,
         useExistingSelection: useExistingSelection,
       );

  final SelectionMode mode;
  final int minCount;
  final SelectionInitial initial;
  final SelectionFilter? filter;

  /// Whether a non-interactive run may answer from the live selection.
  ///
  /// An interactive run always shows the step, with [initial] deciding whether
  /// the current selection is its starting value. Scripts and AI calls also
  /// accept explicit ids before this fallback.
  final bool useExistingSelection;

  /// Whether a single pick accepts immediately.
  ///
  /// A preselection that already contains one object still waits for Enter;
  /// only a selection change after the step starts auto-accepts.
  final bool autoAcceptSingleOnChange;

  @override
  Map<String, Object?> get _schemaFields => {
    'type': 'array',
    'items': {'type': 'integer'},
    'description': '$_schemaDescription (entity ids)',
  };
}
