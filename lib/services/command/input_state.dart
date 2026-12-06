import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_command/host.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../models/input_state.dart';

part 'input_state.g.dart';

/// High-frequency state of one command prompt.
///
/// The field controller owns the text. This notifier carries what the hub has
/// to decide on as the user types: whether Enter may appear, which error
/// belongs under the field, and which existing-name candidate is highlighted.
/// The provider is keyed by a prompt id so each tab keeps its own state.
@Riverpod()
class InputState extends _$InputState implements CommandPromptControls {
  /// Keeps this prompt alive while a command owns it, even before the hub
  /// starts listening. The session closes the link when the prompt ends, so a
  /// finished command does not leave a provider behind.
  KeepAliveLink? _keepAlive;
  bool _released = false;
  void Function(CommandInputView view)? _onChanged;

  InputCandidates? _source;
  bool Function(String text)? _acceptText;
  String _initialText = '';
  bool _initialTouched = false;
  bool _escapeConsumed = false;
  late String _inputId;

  @override
  InputStateModel build(String id) {
    _keepAlive?.close();
    _keepAlive = ref.keepAlive();
    _released = false;
    _inputId = id;
    return const InputStateModel();
  }

  /// The provider key this prompt owns.
  String get inputId => _inputId;

  /// Reports every prompt-state change to the command controller.
  void bindSink(void Function(CommandInputView view)? onChanged) {
    _onChanged = onChanged;
  }

  String get text => state.text;
  String? get error => state.error;
  bool get canAccept => state.canAccept;
  bool get hasError => state.hasError;
  bool get hasCandidateSource => state.hasCandidateSource;
  List<InputCandidate> get candidates => state.candidates;
  bool get candidatesOpen => state.candidatesOpen;
  int get highlighted => state.highlighted;
  InputCandidate? get highlightedCandidate => state.highlightedCandidate;
  bool get allowFreeText => state.allowFreeText;
  String? get emptyLabel => state.emptyLabel;

  /// Projection the command controller publishes to the UI.
  CommandInputView get view => CommandInputView(
    text: state.text,
    error: state.error,
    canAccept: state.canAccept,
    hasCandidateSource: state.hasCandidateSource,
    candidates: state.candidates,
    candidatesOpen: state.candidatesOpen,
    highlighted: state.highlighted,
    allowFreeText: state.allowFreeText,
    emptyLabel: state.emptyLabel,
  );

  bool get _openWithRows => state.candidatesOpen && state.candidates.isNotEmpty;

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
        error: state.error,
        candidates: visible,
        candidatesOpen: true,
        highlighted: 0,
      ),
    );
  }

  /// Moves the highlighted row. The list stays closed when there is none.
  void moveCandidate(int delta) {
    if (!_openWithRows) return;
    final next = (state.highlighted + delta).clamp(
      0,
      state.candidates.length - 1,
    );
    if (next == state.highlighted) return;
    _set(
      state.copyWith(
        highlighted: next,
        canAccept: _canAcceptFor(
          text: state.text,
          candidatesOpen: state.candidatesOpen,
          candidates: state.candidates,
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
    if (!state.candidatesOpen) return;
    _set(
      state.copyWith(
        candidatesOpen: false,
        canAccept: _canAcceptFor(
          text: state.text,
          candidatesOpen: false,
          candidates: state.candidates,
          highlighted: state.highlighted,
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
    if (state.error == error && !state.canAccept) return;
    _set(state.copyWith(error: error, canAccept: false));
  }

  /// Forgets everything when the prompt ends.
  void reset() {
    _source = null;
    _escapeConsumed = false;
    _initialText = '';
    _initialTouched = false;
    if (state == const InputStateModel()) return;
    _set(const InputStateModel());
  }

  /// Releases the provider once the command that owned this prompt is gone.
  ///
  /// Superseding a command and the session's own teardown can both report the
  /// end, so this may run more than once for the same prompt.
  void disposePrompt() {
    if (_released) return;
    _released = true;
    reset();
    _keepAlive?.close();
    _keepAlive = null;
  }

  void _set(InputStateModel next) {
    state = next;
    _onChanged?.call(view);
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

  InputStateModel _build({
    String text = '',
    String? error,
    bool? canAccept,
    List<InputCandidate> candidates = const [],
    bool candidatesOpen = false,
    int highlighted = 0,
  }) {
    final source = _source;
    return InputStateModel(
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
