part of 'command_input.dart';

/// Waits for one or more selected entities.
class SelectionInputSpec extends InputSpec<List<int>> {
  const SelectionInputSpec({
    super.name,
    super.prompt,
    super.description,
    super.required,
    super.emptyPolicy,
    super.presentation,
    super.validator,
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
  String get wireName => 'selection';

  @override
  InputValidation<List<int>> unwrap(InputValue value) {
    final ids = switch (value) {
      SelectionValue(:final ids) => ids,
      EntityValue(:final id) => [id],
      _ => null,
    };
    if (ids == null) {
      return InputValidation.reject('Expected a list of entity ids');
    }
    if (mode == SelectionMode.single && ids.length != 1) {
      return InputValidation.reject('Expected exactly one entity id');
    }
    if (ids.length < minCount) {
      return InputValidation.reject('Expected at least $minCount entity id(s)');
    }
    return InputValidation.accept(ids);
  }

  @override
  InputValue? parseText(String raw) {
    final parts = raw.split(RegExp(r'[,\s]+')).where((part) => part.isNotEmpty);
    final ids = <int>[];
    for (final part in parts) {
      final id = int.tryParse(part);
      if (id != null) ids.add(id);
    }
    return ids.isEmpty ? null : InputValue.selection(ids);
  }

  @override
  bool accepts(InputSpec<Object?> declared) =>
      declared is SelectionInputSpec ||
      declared is EntityInputSpec ||
      super.accepts(declared);

  @override
  InputValue encode(List<int> value) => InputValue.selection(value);

  @override
  InputValue? normalize(Object? raw) {
    if (raw is int) return InputValue.selection([raw]);
    if (raw is num) return InputValue.selection([raw.toInt()]);
    if (raw is List) {
      final ids = <int>[];
      for (final item in raw) {
        if (item is num) {
          ids.add(item.toInt());
        } else if (item is String) {
          final id = int.tryParse(item.trim());
          if (id != null) ids.add(id);
        }
      }
      return ids.isEmpty ? null : InputValue.selection(ids);
    }
    return super.normalize(raw);
  }

  @override
  Map<String, Object?> get _schemaFields => _tagSchema(
    'selection',
    required: ['ids'],
    fields: {
      'ids': {
        'type': 'array',
        'items': {'type': 'integer'},
        'description': '$_schemaDescription (entity ids)',
      },
    },
  );
}
