import 'package:flutter/foundation.dart';

/// High-frequency state of the current command input.
///
/// The field controller still owns the text. This carries what the hub has to
/// decide on as the user types: whether Enter may appear and which error
/// belongs under the field. The hub reads it after each edit instead of
/// rebuilding the whole workspace for every keystroke.
class InputState extends ChangeNotifier {
  String _text = '';
  String? _error;
  bool _canAccept = false;

  String get text => _text;

  String? get error => _error;

  bool get canAccept => _canAccept;

  bool get hasError => _error != null;

  /// Starts a new prompt.
  void begin({bool canAccept = false}) {
    _text = '';
    _error = null;
    _canAccept = canAccept;
    notifyListeners();
  }

  /// Records the typed text after it was validated.
  ///
  /// Any previous rejection belonged to the old text and is dropped as soon as
  /// the user edits the field.
  void setText(String text, {required bool canAccept}) {
    if (_text == text && _error == null && _canAccept == canAccept) return;
    _text = text;
    _error = null;
    _canAccept = canAccept;
    notifyListeners();
  }

  /// Marks the current text as rejected, without changing it.
  ///
  /// A null or empty message means the prompt should stay quiet, which is how
  /// a selection step shows only its object count.
  void reject(String? message) {
    final error = message == null || message.isEmpty ? null : message;
    if (_error == error && !_canAccept) return;
    _error = error;
    _canAccept = false;
    notifyListeners();
  }

  /// Forgets everything when the prompt ends.
  void reset() {
    if (_text.isEmpty && _error == null && !_canAccept) return;
    _text = '';
    _error = null;
    _canAccept = false;
    notifyListeners();
  }
}
