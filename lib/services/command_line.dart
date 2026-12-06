import 'dart:async';
import 'dart:math' as math;

import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../l10n/l10n.dart';
import '../models/command_line.dart';
import 'command/candidate_match.dart';
import 'command/input_state.dart';
import 'layout.dart';
import 'providers.dart';

part 'command_line.g.dart';

/// Optional history cap used by headless tests that check truncation.
@Riverpod(keepAlive: true)
int? commandLineHistoryLimitOverride(Ref ref) => null;

/// A request for a typed value that the command line is currently waiting on.
///
/// This is what lets a command accept `10,20` at the keyboard as readily as a
/// click: the same prompt is offered to the pointer and to the command line at
/// once, and whichever answers first wins.
class PendingEntry {
  PendingEntry({
    required String message,
    required this.completer,
    required this.accept,
    this.rejectMessage,
    List<String> keywords = const [],
    this.finishKeywords = const [],
    bool allowEmpty = false,
    bool allowFinish = false,
    CommandPromptKind kind = CommandPromptKind.point,
    this.candidates,
  }) : prompt = CommandPromptModel(
         message: message,
         keywords: keywords,
         allowEmpty: allowEmpty,
         allowFinish: allowFinish,
         kind: kind,
       );

  /// What the command line shows for this prompt.
  final CommandPromptModel prompt;

  String get message => prompt.message;

  /// Keyword options offered by this prompt, shown as hints.
  List<String> get keywords => prompt.keywords;

  /// Keywords that finish the prompt instead of being parsed as a value.
  ///
  /// A continuous point step shows its Finish option through [keywords] and
  /// lists the same label here, so clicking the chip and typing the word take
  /// the same path.
  final List<String> finishKeywords;

  /// Whether pressing Enter with no text is meaningful, as it is for "finish".
  bool get allowEmpty => prompt.allowEmpty;

  /// Whether the prompt accepts an explicit finish with no value.
  bool get allowFinish => prompt.allowFinish;

  final Completer<Object?> completer;

  /// Parses raw text into a value, or returns null when it is not acceptable.
  /// Returning null leaves the prompt in place so the user can retype.
  final Object? Function(String raw) accept;

  /// Explains a rejected value.
  ///
  /// Null keeps the generic invalid-value line; an empty string keeps the
  /// prompt without an error, which is how a selection step waits for its first
  /// object instead of cancelling.
  final String? Function(String raw)? rejectMessage;

  /// Live field state, attached by the input session that owns this request.
  ///
  /// The command hub reads it for the Enter button and the inline error.
  InputState? state;

  /// Existing names this prompt can offer as candidates, if any.
  final InputCandidates? candidates;

  bool get isDone => completer.isCompleted;

  void supply(Object? value) {
    if (completer.isCompleted) return;
    completer.complete(value);
  }

  void cancel([String reason = 'Cancelled']) {
    if (completer.isCompleted) return;
    completer.completeError(CommandCancelled(reason));
  }

  void finish() {
    if (completer.isCompleted) return;
    completer.complete(const _PromptFinished());
  }
}

/// Sentinel handed to an optional prompt when the user asks to finish rather
/// than to cancel. Input implementations convert it to their "no value" case.
class _PromptFinished {
  const _PromptFinished();
}

/// The state behind the command line and command history.
///
/// Modelled as a notifier rather than as widget state because commands,
/// plugins and the AI agent all write to it, and none of them should need a
/// [BuildContext] to do so.
@Riverpod(keepAlive: true)
class CommandLineNotifier extends _$CommandLineNotifier {
  /// Not persisted. Survives a settings-driven [build] rebuild.
  bool _commandExpanded = false;

  /// Command panel filter text. Global because the command list is global.
  String commandFilter = '';

  @override
  CommandLineModel build() {
    historyLimit = ref.read(commandLineHistoryLimitOverrideProvider) ?? 500;
    ref.onDispose(() {
      for (final entry in _pendingByTab.values) {
        entry.cancel('Closed');
      }
    });
    return CommandLineModel(
      pane: CommandPaneModel(isExpanded: _commandExpanded),
    );
  }

  /// Flips the history open. The taller or shorter height is live layout
  /// state and is not written here.
  void toggleCommandExpanded() {
    _commandExpanded = !state.pane.isExpanded;
    state = state.copyWith(
      pane: state.pane.copyWith(isExpanded: _commandExpanded),
    );
    ref
        .read(layoutNotifierProvider.notifier)
        .resizeCommand(
          _commandExpanded
              ? CommandLineLayout.expandedHeight
              : CommandLineLayout.collapsedHeight,
        );
  }

  late final int historyLimit;

  CommandLineModel get _store => state;

  /// One prompt per drawing tab. Switching tabs swaps the visible prompt
  /// instead of letting one drawing's command line bleed into another.
  final Map<String, PendingEntry> _pendingByTab = {};
  final Map<String, String> _statusByTab = {};
  final Map<String, List<String>> _enteredByTab = {};
  final Map<String, int> _recallByTab = {};
  String? _activeTabId;

  String get _activeKey => _activeTabId ?? '';

  PendingEntry? get pending => _pendingByTab[_activeKey];

  /// The prompt belonging to [tabId], or the active prompt when null.
  PendingEntry? pendingFor(String? tabId) => _pendingByTab[tabId ?? _activeKey];

  /// Switches the command line to [tabId] without touching any pending future.
  void setActiveTab(String? tabId) {
    if (_activeTabId == tabId) return;
    _activeTabId = tabId;
    final key = tabId ?? '';
    _setStore(
      _store.copyWith(
        prompt: _pendingByTab[key]?.prompt,
        status: _statusByTab[key] ?? '',
        offeredInput: null,
        entered: List<String>.from(_enteredByTab[key] ?? const []),
      ),
    );
  }

  /// The prompt to display: whatever a running command last asked for, or the
  /// idle prompt.
  String get promptText => pending?.message ?? _store.status;

  bool get isAwaitingInput => pending != null;

  void write(String message, {HistoryLevel level = HistoryLevel.normal}) {
    if (message.isEmpty) return;
    final lines = [..._store.lines];
    for (final line in message.split('\n')) {
      lines.add(HistoryLineModel(line, level: level));
    }
    while (lines.length > historyLimit) {
      lines.removeAt(0);
    }
    _setStore(_store.copyWith(lines: lines));
  }

  void writeError(String message) => write(message, level: HistoryLevel.error);

  void writeSuccess(String message) =>
      write(message, level: HistoryLevel.success);

  /// Sets the idle prompt for [tabId], which is what a tool shows while it
  /// waits.
  void setStatus(String message, {String? tabId}) {
    final key = tabId ?? _activeKey;
    _statusByTab[key] = message;
    if (key != _activeKey || _store.status == message) return;
    _setStore(_store.copyWith(status: message));
  }

  void clear() {
    _setStore(_store.copyWith(lines: const []));
  }

  void offerInput(String text) {
    _setStore(_store.copyWith(offeredInput: text));
  }

  String? takeOfferedInput() {
    final text = _store.offeredInput;
    if (text != null) _setStore(_store.copyWith(offeredInput: null));
    return text;
  }

  /// Registers a pending request on [tabId] and returns its future.
  ///
  /// Each drawing tab has its own outstanding request, so one drawing can wait
  /// for a point while another keeps working. Switching tabs swaps which
  /// request the keyboard talks to.
  Future<Object?> request(PendingEntry entry, {String? tabId}) {
    final key = tabId ?? _activeKey;
    _pendingByTab[key]?.cancel('Superseded by a new prompt');
    _pendingByTab[key] = entry;
    write(entry.message, level: HistoryLevel.prompt);
    if (key == _activeKey) {
      _setStore(_store.copyWith(prompt: entry.prompt));
    }
    return entry.completer.future.whenComplete(() {
      if (_pendingByTab[key] == entry) {
        _pendingByTab.remove(key);
        if (key == _activeKey) {
          _setStore(_store.copyWith(prompt: null));
        }
      }
    });
  }

  /// Cancels the request outstanding on the active tab, as Escape does.
  void cancelPending([String reason = 'Cancelled']) =>
      cancelPendingFor(_activeKey, reason);

  /// Cancels the request outstanding on [tabId] without touching other tabs.
  void cancelPendingFor(String tabId, [String reason = 'Cancelled']) {
    final entry = _pendingByTab.remove(tabId);
    if (entry == null) return;
    entry.cancel(reason);
    write('*Cancel*', level: HistoryLevel.warning);
    if (tabId == _activeKey) {
      _setStore(_store.copyWith(prompt: null));
    }
  }

  /// Cancels [entry] only when it is still the tab's outstanding prompt.
  ///
  /// A losing pointer/keyboard race tears down its own request. Cancelling by
  /// tab alone would also drop the prompt of a command that has already
  /// replaced it on that tab.
  void cancelPendingEntry(PendingEntry entry, [String reason = 'Superseded']) {
    String? owner;
    for (final key in _pendingByTab.keys) {
      if (!identical(_pendingByTab[key], entry)) continue;
      owner = key;
      break;
    }
    if (owner != null) {
      _pendingByTab.remove(owner);
      if (owner == _activeKey) {
        _setStore(_store.copyWith(prompt: null));
      }
    }
    entry.cancel(reason);
  }

  /// Ends an optional prompt without cancelling the command.
  bool finishPending({String? tabId}) {
    final key = tabId ?? _activeKey;
    final entry = _pendingByTab[key];
    if (entry == null || !entry.allowFinish) return false;
    _pendingByTab.remove(key);
    entry.finish();
    if (key == _activeKey) {
      _setStore(_store.copyWith(prompt: null));
    }
    return true;
  }

  /// Satisfies the outstanding request from the pointer rather than the
  /// keyboard. Returns false when nothing was waiting.
  bool supplyFromPointer(Object? value, {String? tabId}) {
    final key = tabId ?? _activeKey;
    final entry = _pendingByTab.remove(key);
    if (entry == null) return false;
    entry.supply(value);
    if (key == _activeKey) {
      _setStore(_store.copyWith(prompt: null));
    }
    return true;
  }

  /// Handles a line of text the user submitted.
  ///
  /// Returns the text when it was not consumed by a pending prompt, in which
  /// case the caller should treat it as a command to run.
  String? submit(String raw) {
    final key = _activeKey;
    final text = raw.trim();
    if (text.isNotEmpty) {
      final entered = [...(_enteredByTab[key] ?? _store.entered)]..remove(text);
      entered.add(text);
      while (entered.length > 64) {
        entered.removeAt(0);
      }
      _enteredByTab[key] = entered;
      _setStore(_store.copyWith(entered: entered));
    }
    _recallByTab[key] = -1;

    final entry = _pendingByTab[key];
    if (entry == null) return text;

    // Enter never cancels. An optional run of points finishes, and a required
    // answer stays in the field with its error. Escape and the cancel button
    // are the only ways out.
    if (text.isEmpty && entry.allowFinish) {
      _pendingByTab.remove(key);
      entry.state?.reset();
      entry.finish();
      _setStore(_store.copyWith(prompt: null));
      return null;
    }

    // A continuous point step offers Finish as a chip; the same word typed by
    // hand must take the same path instead of failing as an invalid point.
    if (text.isNotEmpty &&
        entry.finishKeywords.any(
          (keyword) => keyword.toLowerCase() == text.toLowerCase(),
        )) {
      _pendingByTab.remove(key);
      entry.state?.reset();
      entry.finish();
      _setStore(_store.copyWith(prompt: null));
      return null;
    }

    final resolved = entry.accept(text);
    if (resolved == null) {
      final rejection = entry.rejectMessage?.call(text);
      entry.state?.reject(rejection ?? _rejectionFor(entry, text));
      return null;
    }
    _pendingByTab.remove(key);
    entry.state?.reset();
    write('  $text');
    entry.supply(resolved);
    _setStore(_store.copyWith(prompt: null));
    return null;
  }

  /// The line under the field when a prompt rejects a value.
  ///
  /// A candidate prompt separates "not in the list" from a malformed value,
  /// matching the list's own empty state. Everything else is generic.
  String _rejectionFor(PendingEntry entry, String text) {
    final l10n = _l10n;
    if (text.isEmpty) return l10n.value_required;
    final candidates = entry.candidates;
    if (candidates != null &&
        !candidates.allowFreeText &&
        matchInputCandidate(candidates, text) == null) {
      return l10n.candidate_no_match_for(text);
    }
    return l10n.invalid_value(text);
  }

  /// Copy for prompts created outside a widget build, such as Finish.
  AppLocalizations get l10n => _l10n;

  AppLocalizations get _l10n =>
      l10nForLanguage(ref.read(appSettingsProvider).appearance.load().language);

  void _setStore(CommandLineModel next) {
    state = next;
  }

  /// Walks back through the active tab's previously entered lines.
  String? recallPrevious() {
    final key = _activeKey;
    final entered = _enteredByTab[key] ?? _store.entered;
    if (entered.isEmpty) return null;
    final index = _recallByTab[key] ?? -1;
    final next = index < 0
        ? entered.length - 1
        : index > 0
        ? index - 1
        : index;
    _recallByTab[key] = next;
    return entered[next];
  }

  String? recallNext() {
    final key = _activeKey;
    final entered = _enteredByTab[key] ?? _store.entered;
    final index = _recallByTab[key] ?? -1;
    if (entered.isEmpty || index < 0) return null;
    if (index >= entered.length - 1) {
      _recallByTab[key] = -1;
      return '';
    }
    final next = index + 1;
    _recallByTab[key] = next;
    return entered[next];
  }
}

/// Parses coordinate entry the way a CAD command line does.
///
/// The four forms all mean different things and users mix them freely within a
/// single command, so they are handled in one place:
/// `10,20` absolute, `@5,0` relative to the last point, `@10<45` relative
/// polar, and `<45` an angle lock at the current distance.
class CoordinateParser {
  const CoordinateParser._();

  /// Parses [raw] into a drawing point. [base] is the last point, needed for
  /// the relative forms. Returns null when the text is not a coordinate.
  static Vec2? parse(String raw, {Vec2? base}) {
    var text = raw.trim();
    if (text.isEmpty) return null;

    final relative = text.startsWith('@');
    if (relative) text = text.substring(1).trim();
    if (text.isEmpty) return null;

    // Polar: length < angle-in-degrees.
    final polarSplit = text.indexOf('<');
    if (polarSplit > 0) {
      final length = double.tryParse(text.substring(0, polarSplit).trim());
      final degrees = double.tryParse(text.substring(polarSplit + 1).trim());
      if (length == null || degrees == null) return null;
      final offset = Vec2.polar(degrees * math.pi / 180, length);
      if (relative) {
        if (base == null) return null;
        return base + offset;
      }
      return offset;
    }

    final parts = text.split(RegExp('[, ]+'));
    if (parts.length < 2) return null;
    final x = double.tryParse(parts[0].trim());
    final y = double.tryParse(parts[1].trim());
    if (x == null || y == null) return null;
    final point = Vec2(x, y);
    if (!relative) return point;
    if (base == null) return null;
    return base + point;
  }

  /// Parses a distance, accepting a plain number.
  static double? parseDistance(String raw) {
    final value = double.tryParse(raw.trim());
    if (value == null || !value.isFinite) return null;
    return value;
  }

  /// Parses an angle given in degrees, returning radians.
  static double? parseAngle(String raw) {
    var text = raw.trim();
    if (text.startsWith('<')) text = text.substring(1).trim();
    final degrees = double.tryParse(text);
    if (degrees == null || !degrees.isFinite) return null;
    return degrees * math.pi / 180;
  }
}
