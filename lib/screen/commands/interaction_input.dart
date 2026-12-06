import 'dart:math' as math;

import 'package:fancad_core/fancad_core.dart';

import '../../models/command_interaction.dart';

/// A value the hub field produced, or the reason it cannot be accepted.
class InteractionInput {
  const InteractionInput.accept(this.value) : error = null;
  const InteractionInput.reject(this.error) : value = null;

  final Object? value;
  final String? error;

  bool get canAccept => error == null && value != null;
}

/// Parses the hub field for the current interaction step.
///
/// The hub owns the text; this function owns only the conversion from typed
/// text to the value the command declared.
InteractionInput parseInteractionInput(InteractionModel model, String raw) {
  final text = raw.trim();
  switch (model) {
    case TextInteractionModel(:final defaultValue):
      if (text.isEmpty) return InteractionInput.accept(defaultValue);
      return InteractionInput.accept(text);
    case NumberInteractionModel(:final defaultValue):
      if (text.isEmpty) return InteractionInput.accept(defaultValue);
      final value =
          CoordinateParser.parseDistance(text) ?? double.tryParse(text);
      return value == null
          ? const InteractionInput.reject('Enter a number.')
          : InteractionInput.accept(value);
    case IntegerInteractionModel(:final defaultValue):
      if (text.isEmpty) return InteractionInput.accept(defaultValue);
      final value = int.tryParse(text);
      return value == null
          ? const InteractionInput.reject('Enter a whole number.')
          : InteractionInput.accept(value);
    case KeywordInteractionModel(:final defaultValue):
      if (text.isEmpty) return InteractionInput.accept(defaultValue);
      final matched = matchInputKeyword(text, model.header.options);
      return matched == null
          ? InteractionInput.reject(
              'Choose ${model.header.options.join(' / ')}.',
            )
          : InteractionInput.accept(matched);
    case ConfirmInteractionModel(:final defaultValue):
      final lower = text.toLowerCase();
      if (lower.isEmpty) return InteractionInput.accept(defaultValue);
      if (lower == 'y' || lower == 'yes') return const InteractionInput.accept(true);
      if (lower == 'n' || lower == 'no') return const InteractionInput.accept(false);
      return const InteractionInput.reject('Answer Yes or No.');
    case PointInteractionModel(:final anchor):
      if (text.isEmpty) {
        return const InteractionInput.reject('Enter a coordinate.');
      }
      final point = CoordinateParser.parse(text, base: anchor);
      return point == null
          ? const InteractionInput.reject('Use x,y or click the drawing.')
          : InteractionInput.accept(point);
    case DistanceInteractionModel(:final anchor):
      if (text.isEmpty) {
        return const InteractionInput.reject('Enter a distance.');
      }
      final direct = CoordinateParser.parseDistance(text);
      if (direct != null) return InteractionInput.accept(direct);
      final point = CoordinateParser.parse(text, base: anchor);
      if (point != null && anchor != null) {
        return InteractionInput.accept(anchor.distanceTo(point));
      }
      return const InteractionInput.reject(
        'Enter a number or click the drawing.',
      );
    case AngleInteractionModel():
      if (text.isEmpty) {
        return const InteractionInput.reject('Enter an angle.');
      }
      final radians = CoordinateParser.parseAngle(text);
      return radians == null
          ? const InteractionInput.reject('Enter an angle.')
          : InteractionInput.accept(radians * 180 / math.pi);
    case SelectionInteractionModel(:final ids, :final canAccept):
      if (text.isEmpty) {
        return canAccept
            ? InteractionInput.accept(ids)
            : const InteractionInput.reject('Select objects first.');
      }
      final parsed = parseTypedIds(text);
      return parsed == null
          ? const InteractionInput.reject('Enter object ids.')
          : InteractionInput.accept(parsed);
    case WindowInteractionModel(:final first):
      if (text.isEmpty) {
        return const InteractionInput.reject('Pick a corner.');
      }
      final point = CoordinateParser.parse(text, base: first);
      return point == null
          ? const InteractionInput.reject('Use x,y or click the drawing.')
          : InteractionInput.accept(point);
    case PointRunInteractionModel(:final points):
      if (text.isEmpty) {
        return const InteractionInput.reject('Enter a coordinate.');
      }
      final point = CoordinateParser.parse(
        text,
        base: points.isEmpty ? null : points.last,
      );
      return point == null
          ? const InteractionInput.reject('Use x,y or click the drawing.')
          : InteractionInput.accept(point);
  }
}


/// Parses the ids a person types into a selection field.
List<int>? parseTypedIds(String raw) {
  final ids = <int>[];
  for (final part in raw.split(RegExp(r'[,;\s]+'))) {
    final id = int.tryParse(part.trim());
    if (id != null) ids.add(id);
  }
  return ids.isEmpty ? null : ids;
}
