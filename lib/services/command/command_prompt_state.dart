import 'dart:async';

import 'package:fancad_command/fancad_command.dart';

import 'command_state.dart';

/// The live state of one command prompt.
///
/// The text field still owns the characters. This object owns the decisions
/// that change as the user types: whether Enter may appear, which error
/// belongs under the field, and which existing-name candidate is highlighted.
///
/// It is pure Dart so the command controller can own it directly. Hosts
/// subscribe to [changes] and render [view]; they never mutate the fields
/// themselves.
class CommandPromptState {
  CommandPromptState({required this.inputId});

  /// Identity of this prompt, unique per command session.
  final String inputId;

  final StreamController<CommandInputView> _changes =
      StreamController<CommandInputView>.broadcast(sync: true);
  final List<void Function()> _listeners = [];

  InputCandidates? _source;
  bool Function(String text)? _acceptText;
  String _initialText = '';
  bool _initialTouched = false;
  bool _escapeConsumed = false;
  bool _disposed = false;

  CommandInputView _view = const CommandInputView();
  CommandPromptView? _prompt;

  /// The current view hosts render for the field.
  CommandInputView get view => _view;

  /// The message and kind the prompt is waiting on, when one is open.
  CommandPromptView? get prompt => _prompt;

  /// Every view change, starting with nothing; hosts read [view] first.
  Stream<CommandInputView> get changes => _changes.stream;

  String get text => _view.text;
  String? get error => _view.error;
  bool get canAccept => _view.canAccept;
  bool get hasError => _view.hasError;
  bool get hasCandidateSource => _view.hasCandidateSource;
  List<InputCandidate> get candidates => _view.candidates;
  bool get candidatesOpen => _view.candidatesOpen;
  int get highlighted => _view.highlighted;
  InputCandidate? get highlightedCandidate => _view.highlightedCandidate;
  bool get allowFreeText => _view.allowFreeText;
  String? get emptyLabel => _view.emptyLabel;

  bool get _openWithRows => _view.candidatesOpen && _view.candidates.isNotEmpty;

  /// Opens the prompt message and kind this state belongs to.
  void openPrompt(CommandPromptView prompt) {
    if (_prompt == prompt) return;
    _prompt = prompt;
    _notify();
  }

  /// Ends the prompt message without discarding the typed state.
  void closePrompt() {
    if (_prompt == null) return;
    _prompt = null;
    _notify();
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
    _escapeConsumed = false;
    _initialText = text;
    _initialTouched = false;
    _set(
      _build(
        text: text,
        canAccept: canAccept,
        candidates: _source?.filtered(text) ?? const [],
        candidatesOpen: false,
        highlighted: 0,
      ),
    );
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
    _escapeConsumed = false;
    _initialTouched = true;
    _set(
      _build(
        text: text,
        candidates: _source?.filtered(text) ?? const [],
        candidatesOpen: _source != null,
        highlighted: 0,
      ),
    );
  }

  /// Mirrors text the field already shows without opening the candidate list.
  ///
  /// The pane uses this when it applies a prefill or a line picked from
  /// history, so the field and the prompt agree without a flash of candidates.
  void syncText(String text) {
    _escapeConsumed = false;
    _set(
      _build(
        text: text,
        candidates: _source?.filtered(text) ?? const [],
        candidatesOpen: false,
        highlighted: 0,
      ),
    );
  }

  /// Opens the candidate list without requiring a character, as Down does.
  void openCandidates() {
    if (_source == null) return;
    _escapeConsumed = false;
    final pristine =
        _initialText.isNotEmpty && text == _initialText && !_initialTouched;
    final visible = _source?.filtered(pristine ? '' : text) ?? const [];
    _set(
      _build(
        text: text,
        error: _view.error,
        candidates: visible,
        candidatesOpen: true,
        highlighted: 0,
      ),
    );
  }

  /// Moves the highlighted row. The list stays closed when there is none.
  void moveCandidate(int delta) {
    if (!_openWithRows) return;
    final next = (_view.highlighted + delta).clamp(
      0,
      _view.candidates.length - 1,
    );
    if (next == _view.highlighted) return;
    _set(
      _view.copyWith(
        highlighted: next,
        canAccept: _canAcceptFor(
          text: _view.text,
          candidatesOpen: _view.candidatesOpen,
          candidates: _view.candidates,
          highlighted: next,
        ),
      ),
    );
  }

  /// Hides the candidate list without changing the text, as Escape does.
  ///
  /// [forEscape] records that the same physical key press still has to be
  /// swallowed by the command field, so it cannot also cancel the command.
  void closeCandidates({bool forEscape = false}) {
    if (forEscape) _escapeConsumed = true;
    if (!_view.candidatesOpen) return;
    _set(
      _view.copyWith(
        candidatesOpen: false,
        canAccept: _canAcceptFor(
          text: _view.text,
          candidatesOpen: false,
          candidates: _view.candidates,
          highlighted: _view.highlighted,
        ),
      ),
    );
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
    if (_view.error == error && !_view.canAccept) return;
    _set(_view.copyWith(error: error, canAccept: false));
  }

  /// Forgets everything when the prompt ends.
  void reset() {
    final hadPrompt = _prompt != null;
    _prompt = null;
    _source = null;
    _escapeConsumed = false;
    _initialText = '';
    _initialTouched = false;
    if (!hadPrompt && _view == const CommandInputView()) return;
    _set(const CommandInputView());
  }

  /// Registers a change listener. Hosts that cannot use [changes] use this.
  void addListener(void Function() listener) => _listeners.add(listener);

  /// Removes a listener added with [addListener].
  void removeListener(void Function() listener) => _listeners.remove(listener);

  /// Releases the stream once the command that owned this prompt is gone.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _prompt = null;
    _source = null;
    _listeners.clear();
    _changes.close();
  }

  void _set(CommandInputView next) {
    if (_disposed) return;
    _view = next;
    _notify();
  }

  void _notify() {
    if (_disposed) return;
    for (final listener in List.of(_listeners)) {
      listener();
    }
    if (!_changes.isClosed) _changes.add(_view);
  }

  /// Whether Enter is available for this text and candidate list.
  bool _canAcceptFor({
    required String text,
    required bool candidatesOpen,
    required List<InputCandidate> candidates,
    required int highlighted,
  }) {
    final accept = _acceptText;
    if (candidatesOpen && candidates.isNotEmpty) {
      // A highlighted row still has to satisfy the command. The protocol lets a
      // prompt offer candidates and reject one of them, so "list is open" alone
      // must not show Enter.
      final candidate = candidates[highlighted.clamp(0, candidates.length - 1)];
      return accept == null || accept(candidate.value);
    }
    return accept?.call(text) ?? false;
  }

  CommandInputView _build({
    String text = '',
    String? error,
    bool? canAccept,
    List<InputCandidate> candidates = const [],
    bool candidatesOpen = false,
    int highlighted = 0,
  }) {
    final source = _source;
    return CommandInputView(
      text: text,
      error: error,
      canAccept:
          canAccept ??
          _canAcceptFor(
            text: text,
            candidatesOpen: candidatesOpen,
            candidates: candidates,
            highlighted: highlighted,
          ),
      hasCandidateSource: source != null,
      candidates: candidates,
      candidatesOpen: candidatesOpen,
      highlighted: highlighted,
      allowFreeText: source?.allowFreeText ?? true,
      emptyLabel: source == null || source.source().isNotEmpty
          ? null
          : source.emptyLabel,
    );
  }
}
