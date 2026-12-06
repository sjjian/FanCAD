import 'package:meta/meta.dart';

/// The result of validating one raw input string.
///
/// A rejected input carries the message shown inside the command hub. It is
/// not part of the text the user typed, so it is never copied or submitted.
@immutable
class InputValidation<T> {
  const InputValidation.accept(this.value) : error = null;
  const InputValidation.reject(this.error) : value = null;

  final T? value;
  final String? error;

  bool get canAccept => error == null && value != null;
}

/// Validates raw text for one input spec.
typedef InputValidator<T> = InputValidation<T> Function(String raw);
