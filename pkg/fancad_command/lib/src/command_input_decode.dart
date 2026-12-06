part of 'command_input.dart';

/// Decodes one caller argument into the shared value model.
///
/// The tagged JSON is the contract. This stays private because it also keeps
/// the earlier raw shapes working while saved scripts and tests migrate; a
/// command author only sees the typed accessors on [CommandArgs].
InputValue? _decodeInputValue(Object? raw, InputSpec<Object?> spec) {
  if (raw == null) return null;
  if (raw is InputValue) return raw;

  if (raw is Map) {
    final kind = raw['kind'];
    if (kind is String) {
      try {
        return InputValue.fromJson(Map<String, Object?>.from(raw));
      } on Object {
        // A JSON parameter may legitimately carry a `kind` field of its own.
        // Only the known tagged variants are envelopes.
        return spec is JsonInputSpec ? InputValue.json(raw) : null;
      }
    }
  }

  // A command-line token is text with no kind; the spec knows what its own
  // token means. This is also why text stays the fallback for a plain string.
  if (raw is String) return spec.parseText(raw);

  return switch (spec) {
    TextInputSpec() || KeywordInputSpec() => InputValue.text('$raw'),
    ConfirmInputSpec() when raw is bool => InputValue.boolean(raw),
    EntityInputSpec() when raw is num => InputValue.entity(raw.toInt()),
    SelectionInputSpec() => _selectionValue(raw),
    JsonInputSpec() => InputValue.json(raw),
    PointInputSpec() || PointOrKeywordInputSpec() => _pointValue(raw),
    PointRunInputSpec() => _pointsValue(raw),
    WindowInputSpec() => _windowValue(raw),
    _ when raw is num => InputValue.number(raw),
    _ when raw is bool => InputValue.boolean(raw),
    _ => null,
  };
}

InputValue? _selectionValue(Object? raw) {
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
  return null;
}

InputValue? _pointValue(Object? raw) {
  final point = CommandArgs.parsePoint(raw);
  return point == null ? null : InputValue.point(point.x, point.y);
}

InputValue? _pointsValue(Object? raw) {
  final points = CommandArgs.parsePoints(raw);
  return points.isEmpty ? null : InputValue.points(points);
}

InputValue? _windowValue(Object? raw) {
  final points = CommandArgs.parsePoints(raw);
  return points.length == 2 ? InputValue.points(points) : null;
}
