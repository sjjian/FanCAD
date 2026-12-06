import 'package:fancad_command/fancad_command.dart';
import 'package:flutter/foundation.dart';

/// High-frequency state of the current command input.
///
/// The field controller still owns the text. This carries what the hub has to
/// decide on as the user types: whether Enter may appear, which error belongs
/// under the field, and which existing-name candidate is highlighted. The hub
/// reads it after each edit instead of rebuilding the whole workspace for
/// every keystroke.
class InputState extends ChangeNotifier {
  String _text = '';
  String? _error;
  bool _canAccept = false;
  InputCandidates? _source;
  List<InputCandidate> _visible = const [];
  bool _candidatesOpen = false;
  int _highlighted = 0;
  bool _escapeConsumed = false;
  bool Function(String text)? _acceptText;

  /// Text a prompt started with, and whether the user has edited it.
  ///
  /// A prefilled field opens the full list on Down rather than a list filtered
  /// to the one value already shown; typing then filters as usual.
  String _initialText = '';
  bool _initialTouched = false;

  String get text => _text;

  String? get error => _error;

  bool get canAccept => _canAccept;

  bool get hasError => _error != null;

  /// Whether this prompt offers existing-name candidates.
  bool get hasCandidateSource => _source != null;

  /// Candidates after the current query, current value pinned first.
  List<InputCandidate> get candidates => _visible;

  bool get candidatesOpen => _candidatesOpen && _source != null;

  int get highlighted => _highlighted;

  InputCandidate? get highlightedCandidate {
    if (!_openWithRows) return null;
    return _visible[_highlighted.clamp(0, _visible.length - 1)];
  }

  bool get _openWithRows => _candidatesOpen && _visible.isNotEmpty;

  bool get allowFreeText => _source?.allowFreeText ?? true;

  /// Text for an empty list because the drawing has none, or null when the
  /// empty list is just a query with no match.
  String? get emptyLabel {
    final source = _source;
    if (source == null || source.source().isNotEmpty) return null;
    return source.emptyLabel;
  }

  /// Starts a new prompt.
  ///
  /// A candidate list starts closed: the user opens it by typing or pressing
  /// Down, so a prefilled or untouched field does not flash a menu.
  void begin({
    bool canAccept = false,
    InputCandidates? candidates,
    String text = '',
  }) {
    _source = candidates;
    _text = text;
    _error = null;
    _canAccept = canAccept;
    _candidatesOpen = false;
    _highlighted = 0;
    _escapeConsumed = false;
    _initialText = text;
    _initialTouched = false;
    _visible = _filtered(text);
    notifyListeners();
  }

  /// Lets the session decide whether the current text is an acceptable answer.
  ///
  /// The session owns the command's validator; this object only turns the
  /// answer and the candidate highlight into the Enter button.
  void bindAcceptance(bool Function(String text) acceptText) {
    _acceptText = acceptText;
  }

  /// Records the typed text, filters candidates and clears an old rejection.
  void updateQuery(String text) {
    _text = text;
    _error = null;
    _escapeConsumed = false;
    _initialTouched = true;
    _visible = _filtered(text);
    if (_source != null) _candidatesOpen = true;
    _highlighted = 0;
    _recomputeCanAccept();
    notifyListeners();
  }

  /// Mirrors text the field already shows without opening the candidate list.
  ///
  /// The pane uses this when it applies a prefill or a line picked from
  /// history, so the field and the prompt agree without a flash of candidates.
  void syncText(String text) {
    _text = text;
    _error = null;
    _escapeConsumed = false;
    _visible = _filtered(text);
    _candidatesOpen = false;
    _highlighted = 0;
    _recomputeCanAccept();
    notifyListeners();
  }

  /// Opens the candidate list without requiring a character, as Down does.
  void openCandidates() {
    if (_source == null) return;
    _escapeConsumed = false;
    final pristine =
        _initialText.isNotEmpty && _text == _initialText && !_initialTouched;
    _visible = _filtered(pristine ? '' : _text);
    if (_candidatesOpen && _highlighted == 0 && _visible.isNotEmpty) {
      _recomputeCanAccept();
      notifyListeners();
      return;
    }
    _candidatesOpen = true;
    _highlighted = 0;
    _recomputeCanAccept();
    notifyListeners();
  }

  /// Moves the highlighted row. The list stays closed when there is none.
  void moveCandidate(int delta) {
    if (!_openWithRows) return;
    final next = (_highlighted + delta).clamp(0, _visible.length - 1);
    if (next == _highlighted) return;
    _highlighted = next;
    _recomputeCanAccept();
    notifyListeners();
  }

  /// Hides the candidate list without changing the text, as Escape does.
  ///
  /// [forEscape] records that the same physical key press still has to be
  /// swallowed by the command field, so it cannot also cancel the command.
  void closeCandidates({bool forEscape = false}) {
    if (forEscape) _escapeConsumed = true;
    if (!_candidatesOpen) {
      notifyListeners();
      return;
    }
    _candidatesOpen = false;
    _recomputeCanAccept();
    notifyListeners();
  }

  /// Whether an Escape that closed the list already happened.
  ///
  /// The window handles Escape before the focused field does, so closing the
  /// list there must leave a note for the field to ignore the same press.
  bool takeEscapeConsumed() {
    if (!_escapeConsumed) return false;
    _escapeConsumed = false;
    return true;
  }

  /// Drops the note when another key proves the Escape press has passed.
  void forgetEscapeConsumed() => _escapeConsumed = false;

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
    final idle =
        _text.isEmpty &&
        _error == null &&
        !_canAccept &&
        _source == null &&
        !_candidatesOpen &&
        _visible.isEmpty;
    if (idle) return;
    _text = '';
    _error = null;
    _canAccept = false;
    _source = null;
    _visible = const [];
    _candidatesOpen = false;
    _highlighted = 0;
    _escapeConsumed = false;
    _initialText = '';
    _initialTouched = false;
    notifyListeners();
  }

  void _recomputeCanAccept() {
    final accept = _acceptText;
    if (_openWithRows) {
      // A highlighted row still has to satisfy the command. The protocol lets a
      // prompt offer candidates and reject one of them, so "list is open" alone
      // must not show Enter.
      final candidate = highlightedCandidate;
      _canAccept =
          candidate != null && (accept == null || accept(candidate.value));
      return;
    }
    _canAccept = accept?.call(_text) ?? false;
  }

  List<InputCandidate> _filtered(String query) {
    final all = _source?.source() ?? const <InputCandidate>[];
    if (all.isEmpty) return const [];
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) {
      return [
        for (final candidate in all)
          if (candidate.current) candidate,
        for (final candidate in all)
          if (!candidate.current) candidate,
      ];
    }
    final exact = <InputCandidate>[];
    final prefix = <InputCandidate>[];
    final contains = <InputCandidate>[];
    for (final candidate in all) {
      final label = candidate.label.toLowerCase();
      final value = candidate.value.toLowerCase();
      if (label == needle || value == needle) {
        exact.add(candidate);
      } else if (label.startsWith(needle) || value.startsWith(needle)) {
        prefix.add(candidate);
      } else if (label.contains(needle) || value.contains(needle)) {
        contains.add(candidate);
      }
    }
    return [
      ..._currentFirst(exact),
      ..._currentFirst(prefix),
      ..._currentFirst(contains),
    ];
  }

  List<InputCandidate> _currentFirst(List<InputCandidate> items) => [
    for (final candidate in items)
      if (candidate.current) candidate,
    for (final candidate in items)
      if (!candidate.current) candidate,
  ];
}
