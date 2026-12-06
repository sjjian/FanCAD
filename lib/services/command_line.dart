import 'dart:async';

import 'package:fancad_command/fancad_command.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../l10n/l10n.dart';
import '../models/command_line.dart';
import 'layout.dart';
import 'providers.dart';

part 'command_line.g.dart';

/// Optional history cap used by headless tests that check truncation.
@Riverpod(keepAlive: true)
int? commandLineHistoryLimitOverride(Ref ref) => null;

/// The state behind the command line and command history.
///
/// This notifier owns history, status and recall only. The current input is
/// [CommandSessionModel] on `commandViewProvider`; the line never stores a
/// pending question of its own.
@Riverpod(keepAlive: true)
class CommandLineNotifier extends _$CommandLineNotifier {
  /// Not persisted. Survives a settings-driven [build] rebuild.
  bool _commandExpanded = false;

  /// Command panel filter text. Global because the command list is global.
  String commandFilter = '';

  late final int historyLimit;

  final Map<String, String> _statusByTab = {};
  final Map<String, List<String>> _enteredByTab = {};
  final Map<String, int> _recallByTab = {};
  String? _activeTabId;

  String get _activeKey => _activeTabId ?? '';

  CommandLineModel get _store => state;

  @override
  CommandLineModel build() {
    historyLimit = ref.read(commandLineHistoryLimitOverrideProvider) ?? 500;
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

  /// Switches the command line to [tabId] without touching any pending future.
  void setActiveTab(String? tabId) {
    if (_activeTabId == tabId) return;
    _activeTabId = tabId;
    final key = tabId ?? '';
    _setStore(
      _store.copyWith(
        status: _statusByTab[key] ?? '',
        offeredInput: null,
        entered: List<String>.from(_enteredByTab[key] ?? const []),
      ),
    );
  }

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

  /// Remembers one line the user submitted, so Up recalls it.
  void recordEntered(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return;
    final key = _activeKey;
    final entered = [...(_enteredByTab[key] ?? _store.entered)]..remove(text);
    entered.add(text);
    while (entered.length > 64) {
      entered.removeAt(0);
    }
    _enteredByTab[key] = entered;
    _recallByTab[key] = -1;
    _setStore(_store.copyWith(entered: entered));
  }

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
