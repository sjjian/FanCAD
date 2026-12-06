import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:fancad_command/host.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../commands/builtins.dart';
import '../commands/file/commands.dart';
import '../l10n/l10n.dart';
import '../models/command_line.dart';
import '../models/fonts.dart';
import '../models/settings.dart';
import '../models/workspace.dart';
import '../storage/workspace.dart';
import 'assistant_images.dart';
import 'clipboard.dart';
import 'command/command_runtime.dart';
import 'command/command_session.dart';
import 'command/interactive_input.dart';
import 'command_catalog.dart';
import 'command_line.dart';
import 'fonts.dart';
import 'frame_timing.dart';
import 'layout.dart';
import 'providers.dart';
import 'shx_fonts.dart';

part 'workspace.g.dart';

/// One-shot reply for an [ApprovalRequestModel].
///
/// [approve] / [reject] complete the handshake; this is not persisted.
class PendingApproval {
  PendingApproval(this.request);

  final ApprovalRequestModel request;
  final Completer<bool> _completer = Completer<bool>();

  Future<bool> get decision => _completer.future;

  void approve() {
    if (!_completer.isCompleted) _completer.complete(true);
  }

  void reject() {
    if (!_completer.isCompleted) _completer.complete(false);
  }
}

/// One finished interactive command, for the guide HUD's short result line.
///
/// The same message still goes to history; this is only the transient copy the
/// canvas shows before returning to the idle guide.
class CommandOutcomeNotice {
  const CommandOutcomeNotice({
    required this.sessionId,
    required this.message,
    required this.isError,
  });

  /// Drawing tab the command ran on, so a result never leaks into another tab.
  final String sessionId;

  final String message;
  final bool isError;
}

/// Builds [FileCommands] for a workspace. Tests override this instead of
/// constructing the notifier by hand.
typedef WorkspaceFileCommandsFactory =
    FileCommands Function(WorkspaceNotifier workspace);

/// Optional [FileCommands] used by headless tests that stub open / save.
@Riverpod(keepAlive: true)
WorkspaceFileCommandsFactory? workspaceFileCommandsOverride(Ref ref) => null;

/// The application state: open documents, the command registry, and the wiring
/// that lets a command reach the UI.
///
/// This is the object that owns the "one write path" guarantee. Every mutation —
/// from a toolbar button, a typed command, an extension, or the model — is a
/// [CommandRegistry.run] call routed through here, so there is exactly one place
/// where a change can be observed, logged, undone or refused.
@Riverpod(keepAlive: true)
class WorkspaceNotifier extends _$WorkspaceNotifier
    implements CommandServices, RenderStatsSource, CommandSessionHost {
  /// How many paths Open Recent and the start-page history keep.
  static const int maxRecentFiles = 100;

  @override
  WorkspaceModel build() {
    commands = ref.read(commandRegistryProvider);
    commandCatalog = CommandCatalog(commands);
    clipboard = ref.read(clipboardProvider);
    drawingFiles = ref.read(drawingFilesProvider);
    _drawing = ref.read(appSettingsProvider).workspace;
    _draft = _drawing.load();
    snapEngine = SnapEngine(
      enabled: _draft.snapEnabled,
      snapToGrid: _draft.showGrid,
      modes: _restoreSnapModes(),
      tracking: TrackingSettings(
        ortho: _draft.ortho,
        polar: _draft.polar,
        polarIncrement: _draft.polarIncrement,
      ),
      // One engine serves every tab, so resolve the cache at call time: the
      // key is an entity id and another drawing's geometry must never reply.
      cacheProvider: () => activeDrawing?.renderer.tessellation,
      measureProvider: () => activeDrawing?.renderer.textMeasure,
    );
    final fileCommands =
        ref.read(workspaceFileCommandsOverrideProvider)?.call(this) ??
        FileCommands(
          openFile: (path) async => await openFile(path) != null,
          newDocument: newDocument,
          closeActive: (session, {bool force = false}) =>
              closeSession(session, force: force),
          saveActive: (session, path) => saveSession(session, path),
          recentFiles: () => _draft.recentFiles,
          listSessions: () => [for (final id in state.sessionIds) ?session(id)],
          activeSessionId: () => activeSession?.id,
          activateDrawing: activateDrawing,
        );
    final registration = registerBuiltinCommands(
      commands,
      fileCommands: fileCommands,
      clipboard: clipboard,
    );
    ref.onDispose(() {
      registration.dispose();
      _teardown();
    });
    // Always listen so a font library resync invalidates every tab's text
    // tessellation cache before the canvas repaints on the new revision.
    ref.listen(shxFontsNotifierProvider.select((s) => s.revision), (
      previous,
      next,
    ) {
      if (previous != null && next != previous) {
        for (final host in _hosts.values) {
          host.invalidateAll();
        }
      }
    });
    // File-backed settings only: an in-memory store must not walk the disk.
    if (ref.read(settingsProvider).file != null) {
      ref.read(fontsNotifierProvider);
      // Clearing the font library is the one change that should let a drawing
      // ask again; picking a different folder changes the missing set, so it
      // already produces a new key.
      ref.listen(fontsNotifierProvider.select((s) => s.activeDirectory), (
        previous,
        next,
      ) {
        if (previous != null && next == null) _shxCheckedDrawings.clear();
      });
      unawaited(Future<void>.microtask(reloadShxFonts));
    }
    return WorkspaceModel(
      snapEnabled: snapEngine.enabled,
      ortho: snapEngine.tracking.ortho,
      polar: snapEngine.tracking.polar,
      snapModes: [for (final mode in snapEngine.modes) mode.name],
      recentFiles: _draft.recentFiles,
    );
  }

  late CommandRegistry commands;

  /// The UI-facing command view, with hidden groups already filtered out.
  ///
  /// [commands] remains the execution registry so MCP, AI and explicit ids
  /// still reach commands that are not currently offered in the UI.
  late CommandCatalog commandCatalog;

  @override
  late DrawingFileService drawingFiles;
  late WorkspaceStore _drawing;
  DrawingModel _draft = const DrawingModel();
  @override
  CommandLineNotifier get commandLine =>
      ref.read(commandLineNotifierProvider.notifier);

  @override
  CommandRegistry get commandRegistry => commands;

  @override
  CommandServices get commandServices => this;

  @override
  String get locale => ref.read(appSettingsProvider).appearance.load().language;

  /// Canvas colour of the current theme. Screenshots match this; plots do not.
  @override
  int? get canvasColor {
    final preference = ref.read(appSettingsProvider).appearance.load().theme;
    final platformDark =
        PlatformDispatcher.instance.platformBrightness == Brightness.dark;
    return preference.canvasArgb(platformDark: platformDark);
  }

  /// Snapping is application-wide rather than per-tab, because the toggles live
  /// on the canvas HUD and users expect them to stay put when switching tabs.
  late final SnapEngine snapEngine;

  /// Geometry clipboard shared by every open tab. COPYCLIP writes here;
  /// PASTECLIP in another drawing reads it. Not the OS clipboard.
  late final ClipboardStore clipboard;

  bool _disposed = false;

  /// Logical pixels of the side panes covering the canvas. The camera stays
  /// the full widget; [describeView] and zoom-extents read this crop.
  ({double left, double right}) _viewOcclusion = (left: 0, right: 0);

  void noteViewOcclusion({required double left, required double right}) {
    _viewOcclusion = (left: left, right: right);
  }

  WorkspaceModel get _store => state;
  final Map<String, DocumentTab> _hosts = {};

  /// A tool-bearing tab for host commands that run with no drawing open.
  ///
  /// It is not in the tab strip. Reused so the command context does not leak a
  /// provider or an engine every time the user opens the file menu.
  DocumentTab? _transientTab;

  /// In-flight opens, keyed by file identity, so a second click waits on the
  /// same read instead of starting another tab.
  final Map<String, Future<DocumentTab?>> _opening = {};
  int _nextSessionId = 1;
  final Map<DocumentTab, StreamSubscription<Set<int>>> _selectionReveals = {};

  final StreamController<PendingApproval> _approvals =
      StreamController<PendingApproval>.broadcast();
  final StreamController<String> _panelReveals =
      StreamController<String>.broadcast();
  final StreamController<ShxFontPromptModel> _shxFontPrompts =
      StreamController<ShxFontPromptModel>.broadcast();
  final StreamController<int> _textEditRequests =
      StreamController<int>.broadcast();
  final StreamController<int> _attributeEditRequests =
      StreamController<int>.broadcast();
  final StreamController<int> _hatchEditRequests =
      StreamController<int>.broadcast();
  final StreamController<void> _commandFocusRequests =
      StreamController<void>.broadcast();
  final StreamController<CommandOutcomeNotice> _commandOutcomes =
      StreamController<CommandOutcomeNotice>.broadcast();

  /// Command sessions of every open drawing tab.
  ///
  /// Resolved lazily so a rebuild of this notifier does not bind a second
  /// runtime; the host is the workspace itself, which avoids a provider cycle.
  late final CommandRuntime commandRuntime = ref.read(commandRuntimeProvider)
    ..bind(this, toolFor: (tabId) => _hosts[tabId]?.tools);

  /// A prompt a form opened outside a command session, such as the block or
  /// layer picker before an edit dialog.
  CommandPromptState? _transientPromptState;
  String? _transientPromptTab;
  int _nextTransientPromptId = 0;

  /// Prompt operations for [tabId], from the command or a transient form.
  CommandPromptState? promptControlsFor(String tabId) =>
      commandRuntime.promptControlsFor(tabId) ??
      (_transientPromptTab == tabId ? _transientPromptState : null);

  Timer? _flashTimer;

  List<DocumentTab> get tabs => List.unmodifiable([
    for (final session in _store.sessions) ?_hosts[session.id],
  ]);

  DocumentTab? get active {
    final session = _store.active;
    if (session == null) return null;
    return _hosts[session.id];
  }

  /// Recent drawing paths in most-recent-first order.
  List<String> get recentFiles => List.unmodifiable(_draft.recentFiles);

  /// The active tab when it is a real drawing, not the start screen or a file
  /// that is still opening.
  DocumentTab? get activeDrawing {
    final tab = active;
    if (tab == null || tab.isStartPage || tab.isOpeningShell) return null;
    return tab;
  }

  bool get hasDocument => activeDrawing != null;

  DocumentSession? session(String id) {
    final key = id.trim();
    if (key.isEmpty) return null;
    for (final record in _store.sessions) {
      if (record.isStartPage || record.loading || record.openError.isNotEmpty) {
        continue;
      }
      if (record.id != key) continue;
      return _hosts[record.id]?.session;
    }
    return null;
  }

  DocumentSession? get activeSession => activeDrawing?.session;

  /// Fires when something asks the user to approve a change.
  Stream<PendingApproval> get approvals => _approvals.stream;

  /// Fires when a command asks for a panel to be brought forward.
  Stream<String> get panelReveals => _panelReveals.stream;

  /// Fires when an open drawing is missing SHX fonts that a discovered CAD
  /// folder can supply.
  Stream<ShxFontPromptModel> get shxFontPrompts => _shxFontPrompts.stream;

  /// Fires when the command hub should take keyboard focus.
  ///
  /// A prompt opened by a panel or a menu leaves focus on the widget that was
  /// clicked, so the field would ignore typing until the user clicked it.
  Stream<void> get commandFocusRequests => _commandFocusRequests.stream;

  /// Asks the window to focus the command hub.
  void requestCommandFocus() {
    if (_commandFocusRequests.isClosed) return;
    _commandFocusRequests.add(null);
  }

  /// Fires when an interactive command finishes with something to report.
  Stream<CommandOutcomeNotice> get commandOutcomes => _commandOutcomes.stream;

  /// Fires when a property row asks for the canvas text editor.
  Stream<int> get textEditRequests => _textEditRequests.stream;

  /// Opens the canvas text editor for [entityId] on the active drawing.
  void requestTextEdit(int entityId) {
    if (_textEditRequests.isClosed) return;
    _textEditRequests.add(entityId);
  }

  /// Fires when a property row asks to edit a block reference's attributes.
  Stream<int> get attributeEditRequests => _attributeEditRequests.stream;

  /// Opens the attribute editor for [entityId] on the active drawing.
  @override
  void requestAttributeEdit(int entityId) {
    if (_attributeEditRequests.isClosed) return;
    _attributeEditRequests.add(entityId);
  }

  /// Fires when a property row asks for the hatch editor.
  Stream<int> get hatchEditRequests => _hatchEditRequests.stream;

  /// Opens the hatch editor for [entityId] on the active drawing.
  void requestHatchEdit(int entityId) {
    if (_hatchEditRequests.isClosed) return;
    _hatchEditRequests.add(entityId);
  }

  /// Points collected by the active tab's in-flight interactive command.
  int get collectedPointCount {
    final id = _store.activeSessionId;
    return (id == null
            ? null
            : commandRuntime.inputFor(id)?.collectedPointCount) ??
        _store.collectedPointCount;
  }

  /// Holds [ids] on the active session until the caller clears them.
  ///
  /// Used by the assistant while a change set is waiting in chat. Command
  /// approval highlights stay on [WorkspaceModel.approval].
  void setPendingHighlights(List<int> ids) {
    final session = _store.active;
    if (session == null) return;
    if (_sameIds(session.heldIds, ids)) return;
    _replaceSession(
      session.id,
      (record) => record.copyWith(heldIds: List<int>.unmodifiable(ids)),
    );
  }

  /// Pulses [ids] on the canvas, then clears them so they do not stick.
  void flashHighlights(List<int> ids) {
    _flashTimer?.cancel();
    final session = _store.active;
    if (session == null) return;
    final id = session.id;
    _replaceSession(id, (record) => record.copyWith(flashIds: ids));
    if (ids.isEmpty) return;
    _flashTimer = Timer(const Duration(milliseconds: 700), () {
      _replaceSession(id, (record) => record.copyWith(flashIds: const []));
    });
  }

  /// Holds [ids] while the pointer is over a chip or `#id` in chat.
  void setHoverHighlights(List<int> ids) {
    final session = _store.active;
    if (session == null) return;
    if (_sameIds(session.hoverIds, ids)) return;
    _replaceSession(session.id, (record) => record.copyWith(hoverIds: ids));
  }

  static bool _sameIds(List<int> a, List<int> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void setAssistantBusy(bool value) {
    if (_store.assistantBusy == value) return;
    if (value) {
      for (final tab in _hosts.values) {
        tab.tools.cancelGesture();
      }
    }
    _setStore(_store.copyWith(assistantBusy: value));
  }

  /// Feeds a value into the command line prompt the human is sitting in.
  Map<String, Object?> supplyInteractive(Map<String, Object?> args) {
    final pending = commandLine.pending;
    if (pending == null) {
      return {
        'status': 'failed',
        'message': 'No command is waiting for input.',
      };
    }
    final point = CommandArgs.parsePoint(args['point']);
    if (point != null) {
      commandLine.supplyFromPointer(point);
      return {
        'status': 'ok',
        'supplied': 'point',
        'point': [point.x, point.y],
      };
    }
    final keyword = '${args['keyword'] ?? ''}'.trim();
    if (keyword.isNotEmpty) {
      commandLine.supplyFromPointer(keyword);
      return {'status': 'ok', 'supplied': 'keyword', 'keyword': keyword};
    }
    final number = args['number'];
    if (number is num) {
      commandLine.supplyFromPointer(number.toDouble());
      return {'status': 'ok', 'supplied': 'number', 'number': number};
    }
    final rawIds = args['ids'];
    final ids = rawIds is List
        ? [
            for (final id in rawIds)
              if (id is num) id.toInt(),
          ]
        : const <int>[];
    if (ids.isNotEmpty) {
      commandLine.supplyFromPointer(ids);
      return {'status': 'ok', 'supplied': 'ids', 'ids': ids};
    }
    return {
      'status': 'failed',
      'message':
          'session.supply needs a point, number, keyword or ids matching '
          'the current prompt.',
    };
  }

  // -------------------------------------------------------------------------
  // Documents
  // -------------------------------------------------------------------------

  /// Creates an empty drawing and makes it active.
  ///
  /// A start tab already on screen is reused so plus-then-New does not leave
  /// an extra blank tab behind.
  DocumentTab newDocument({String? title, CadDocument? document}) {
    final current = active;
    if (current != null && current.isStartPage && document == null) {
      current.promoteToDrawing(title: title);
      return current;
    }
    final engine = AdvancedCadEngine.fromDocument(
      document ?? CadDocument(),
      id: '${_nextSessionId++}',
      title: title,
      files: drawingFiles,
    );
    final tab = _adopt(_createTab(engine), _openRecord(engine));
    _discardIdleStartPages();
    return tab;
  }

  /// Opens the start screen in a tab, or brings an existing one forward.
  DocumentTab openStartTab() {
    for (var i = 0; i < _store.sessions.length; i++) {
      if (!_store.sessions[i].isStartPage) continue;
      activate(i);
      return _hosts[_store.sessions[i].id]!;
    }
    final engine = AdvancedCadEngine.create(
      id: '${_nextSessionId++}',
      files: drawingFiles,
    );
    return _adopt(_createTab(engine), _openRecord(engine, isStartPage: true));
  }

  /// Opens [path]. The tab appears before the file is read, so the start page
  /// does not sit still for the whole load. Failures stay on that tab.
  Future<DocumentTab?> openFile(String path) async {
    final target = path.trim();
    if (target.isEmpty) {
      notify('There is no file to open.', isError: true);
      return null;
    }
    final stored = _fileIdentity(target);
    final pending = _opening[stored];
    if (pending != null) {
      _activateStored(stored);
      return pending;
    }
    // An already-open file is activated rather than opened twice; two tabs onto
    // one file with independent undo stacks is a data-loss trap. Compare the
    // resolved file, so a symlink or a `./` in the path is not a second tab.
    // Do this before the exists check: a tab whose path vanished on disk
    // should still come to the front. A failed open is the same tab too — a
    // second click shows that failure again instead of stacking another one.
    for (var i = 0; i < _store.sessions.length; i++) {
      final record = _store.sessions[i];
      final tab = _hosts[record.id];
      if (tab == null || !_sameDrawingFile(tab.filePath, target)) continue;
      activate(i);
      _discardIdleStartPages();
      if (record.loading || record.openError.isNotEmpty) return null;
      return tab;
    }
    final future = _readIntoNewTab(target, stored);
    _opening[stored] = future;
    try {
      return await future;
    } finally {
      if (identical(_opening[stored], future)) {
        // remove() yields the future already awaited above.
        _opening.remove(stored)?.ignore();
      }
    }
  }

  /// Puts an empty tab for [stored] on screen before the read starts.
  DocumentTab _openPlaceholder(String stored) {
    final engine = AdvancedCadEngine.fromDocument(
      CadDocument(),
      id: '${_nextSessionId++}',
      filePath: stored,
      files: drawingFiles,
    );
    final tab = _adopt(
      _createTab(engine),
      _openRecord(engine).copyWith(loading: true),
    );
    _discardIdleStartPages();
    return tab;
  }

  Future<DocumentTab?> _readIntoNewTab(String target, String stored) async {
    final placeholder = _openPlaceholder(stored);
    if (!File(target).existsSync()) {
      _dropRecent(target);
      _failOpen(placeholder, '$target is missing and was removed from Recent.');
      return null;
    }
    OpenedDrawing result;
    try {
      commandLine.write('Opening $target ...');
      result = await drawingFiles.open(target);
    } on DrawingFileException catch (error) {
      _failOpen(placeholder, error.message);
      return null;
    } catch (error) {
      _failOpen(placeholder, 'Could not open $target: $error');
      return null;
    }
    return _commitOpen(placeholder, result, stored);
  }

  void _failOpen(DocumentTab tab, String message) {
    if (indexOfSession(tab.session) < 0) return;
    commandLine.writeError(message);
    _replaceSession(
      tab.session.id,
      (record) => record.copyWith(loading: false, openError: message),
    );
  }

  /// Replaces [placeholder] with the drawing that finished reading.
  ///
  /// The slot and the active index stay put, so a tab the user switched away
  /// from does not steal focus when the file arrives. A placeholder they
  /// already closed is left closed.
  DocumentTab? _commitOpen(
    DocumentTab placeholder,
    OpenedDrawing result,
    String stored,
  ) {
    final index = indexOfSession(placeholder.session);
    if (index < 0) return null;
    final engine = AdvancedCadEngine.fromDocument(
      result.document,
      id: '${_nextSessionId++}',
      filePath: stored,
      diagnostics: result.diagnostics,
      files: drawingFiles,
    );
    final tab = _createTab(engine);
    _swapHost(index, tab, _openRecord(engine, diagnostics: result.diagnostics));
    tab.viewport.zoomToExtents(engine.session.document);
    _rememberRecent(stored);
    if (identical(tab, active)) unawaited(reloadShxFonts());
    commandLine.writeSuccess(
      'Opened ${result.entityCount} entities in '
      '${result.totalTime.inMilliseconds} ms.',
    );
    for (final diagnostic in result.diagnostics.take(20)) {
      commandLine.write(diagnostic, level: HistoryLevel.warning);
    }
    if (result.diagnostics.length > 20) {
      commandLine.write(
        '... and ${result.diagnostics.length - 20} more warnings.',
        level: HistoryLevel.warning,
      );
    }
    return tab;
  }

  void _activateStored(String stored) {
    for (var i = 0; i < _store.sessions.length; i++) {
      final tab = _hosts[_store.sessions[i].id];
      if (tab == null || !_sameDrawingFile(tab.filePath, stored)) continue;
      activate(i);
      return;
    }
  }

  /// Puts [tab] in the slot [index] held, without moving the active tab.
  void _swapHost(int index, DocumentTab tab, WorkspaceSessionModel record) {
    final previousId = _store.sessions[index].id;
    final old = _hosts.remove(previousId);
    if (old != null) {
      _selectionReveals.remove(old)?.cancel();
      old.removeListener(_onHostTick);
      ref.invalidate(documentTabNotifierProvider(previousId));
    }
    _hosts[record.id] = tab;
    tab.bindStore(
      read: () => _sessionRecord(record.id),
      write: (update) => _replaceSession(record.id, update),
    );
    tab.addListener(_onHostTick);
    _selectionReveals[tab] = tab.session.selection.changes.listen((ids) {
      if (ids.isEmpty || !identical(tab, active)) return;
      revealPanel('properties');
    });
    final sessions = [..._store.sessions];
    sessions[index] = record;
    _setStore(_store.copyWith(sessions: sessions));
  }

  /// Writes the active document, returning the path written or null.
  ///
  /// Saving chooses a format the document can actually represent: DWG when the
  /// writer covers every object, otherwise a sibling DXF. Losing work is not an
  /// acceptable failure mode; a clearly named sidecar file is.
  Future<String?> saveActive([String? path]) async {
    final tab = activeDrawing;
    if (tab == null) {
      notify('There is no drawing to save.', isError: true);
      return null;
    }
    return saveTab(tab, path);
  }

  /// Writes [session]'s tab, used by `file.save` when MCP targets a background
  /// drawing.
  Future<String?> saveSession(DocumentSession session, [String? path]) async {
    final tab = tabForSession(session);
    if (tab == null) {
      notify('There is no drawing to save.', isError: true);
      return null;
    }
    return saveTab(tab, path);
  }

  Future<String?> saveTab(DocumentTab tab, [String? path]) async {
    final previousPath = tab.filePath;
    final target = (path ?? tab.filePath)?.trim();
    if (target == null || target.isEmpty) {
      notify('There is no path to save to.', isError: true);
      return null;
    }

    try {
      final outcome = await tab.engine.save(target);
      final written = _fileIdentity(outcome.path);
      _rememberRecent(written);
      if (outcome.usedFallback && outcome.reason.isNotEmpty) {
        notify(outcome.reason);
      }
      if (previousPath != tab.filePath && identical(tab, active)) {
        unawaited(reloadShxFonts());
      }
      return written;
    } catch (error) {
      notify('Could not save $target: $error', isError: true);
      return null;
    }
  }

  DocumentTab _createTab(CadEngine engine) {
    final tab = ref.read(
      documentTabNotifierProvider(engine.session.id).notifier,
    );
    tab.attach(
      engine: engine,
      snapEngine: snapEngine,
      selectionTool: _selectionTool(),
      onWrite: commandLine.write,
    );
    return tab;
  }

  DocumentTab _transient() {
    final existing = _transientTab;
    if (existing != null) return existing;
    final engine = AdvancedCadEngine.create(
      id: 'transient',
      files: drawingFiles,
    );
    return _transientTab = _createTab(engine);
  }

  DocumentTab _adopt(DocumentTab tab, WorkspaceSessionModel record) {
    _hosts[record.id] = tab;
    tab.bindStore(
      read: () => _sessionRecord(record.id),
      write: (update) => _replaceSession(record.id, update),
    );
    tab.addListener(_onHostTick);
    // A pick that names objects brings Properties forward so the left pane
    // matches what is on the canvas, instead of staying on Layers.
    _selectionReveals[tab] = tab.session.selection.changes.listen((ids) {
      if (ids.isEmpty || !identical(tab, active)) return;
      revealPanel('properties');
    });
    _setStore(
      _store.copyWith(
        sessions: [..._store.sessions, record],
        activeIndex: _store.sessions.length,
      ),
    );
    return tab;
  }

  WorkspaceSessionModel _sessionRecord(String id) {
    for (final session in _store.sessions) {
      if (session.id == id) return session;
    }
    throw StateError('Workspace session $id is not open');
  }

  void _setStore(WorkspaceModel next) {
    if (_disposed) return;
    final previousActive = state.activeSessionId;
    final activeId = next.activeSessionId;
    state = next;
    if (activeId != previousActive) {
      commandLine.setActiveTab(activeId);
    }
  }

  WorkspaceSessionModel _openRecord(
    CadEngine engine, {
    bool isStartPage = false,
    List<String> diagnostics = const [],
  }) {
    return WorkspaceSessionModel(
      id: engine.session.id,
      isStartPage: isStartPage,
      showGrid: _draft.showGrid,
      diagnostics: diagnostics,
      title: engine.title,
      isDirty: engine.isDirty,
    );
  }

  /// Viewport / tools also notify the tab. Only title and dirty tick the store.
  void _onHostTick() => _syncTabStripChrome();

  void _syncTabStripChrome() {
    if (_disposed) return;
    var changed = false;
    final sessions = <WorkspaceSessionModel>[];
    for (final session in _store.sessions) {
      final tab = _hosts[session.id];
      if (tab == null ||
          (session.title == tab.title && session.isDirty == tab.isDirty)) {
        sessions.add(session);
        continue;
      }
      changed = true;
      sessions.add(session.copyWith(title: tab.title, isDirty: tab.isDirty));
    }
    if (changed) _setStore(_store.copyWith(sessions: sessions));
  }

  bool _replaceSession(
    String id,
    WorkspaceSessionModel Function(WorkspaceSessionModel) update,
  ) {
    final sessions = <WorkspaceSessionModel>[];
    var found = false;
    for (final session in _store.sessions) {
      if (session.id == id) {
        sessions.add(update(session));
        found = true;
      } else {
        sessions.add(session);
      }
    }
    if (!found) return false;
    _setStore(_store.copyWith(sessions: sessions));
    return true;
  }

  void activate(int index) {
    if (index < 0 ||
        index >= _store.sessions.length ||
        index == _store.activeIndex) {
      return;
    }
    _setStore(_store.copyWith(activeIndex: index));
    snapEngine.snapToGrid = _store.sessions[index].showGrid;
    if (!_store.sessions[index].isStartPage) {
      // A different drawing can carry its own font folder. The notifier skips
      // the rescan when the search path is unchanged.
      unawaited(reloadShxFonts());
    }
  }

  void activateTab(DocumentTab tab) {
    for (var i = 0; i < _store.sessions.length; i++) {
      if (_store.sessions[i].id == tab.session.id) {
        activate(i);
        return;
      }
    }
  }

  /// Open drawing for [selector], or the active tab when [selector] is empty.
  ///
  /// Matches session id, then file path, then a unique title. Duplicate titles
  /// are not a match — use an id from [sessionIds].
  DocumentTab? findDrawing(String? selector) {
    final key = selector?.trim() ?? '';
    if (key.isEmpty) return activeDrawing;

    for (final tab in tabs) {
      if (tab.isStartPage || tab.isOpeningShell) continue;
      if (tab.session.id == key) return tab;
    }
    for (final tab in tabs) {
      if (tab.isStartPage || tab.isOpeningShell) continue;
      if (_sameDrawingFile(tab.filePath, key)) return tab;
    }
    DocumentTab? titled;
    var matches = 0;
    for (final tab in tabs) {
      if (tab.isStartPage || tab.isOpeningShell) continue;
      if (tab.title != key) continue;
      titled = tab;
      matches += 1;
    }
    if (matches == 1) return titled;
    return null;
  }

  /// Error for a [findDrawing] miss, including duplicate-title candidates.
  String drawingNotFoundMessage(String selector) {
    final key = selector.trim();
    final ids = [
      for (final tab in tabs)
        if (tab.title == key) tab.session.id,
    ];
    if (ids.length > 1) {
      return 'Title "$key" matches more than one drawing (ids: ${ids.join(', ')}). '
          'Use an id from file.list.';
    }
    return 'No open drawing matches "$key".';
  }

  /// Brings [selector] to the front. Returns an error message, or null.
  String? activateDrawing(String selector) {
    final tab = findDrawing(selector);
    if (tab == null) return drawingNotFoundMessage(selector);
    activateTab(tab);
    return null;
  }

  DocumentTab? tabForSession(DocumentSession session) {
    final index = indexOfSession(session);
    if (index < 0) return null;
    return _hosts[_store.sessions[index].id];
  }

  int indexOfSession(DocumentSession session) {
    for (var i = 0; i < _store.sessions.length; i++) {
      final tab = _hosts[_store.sessions[i].id];
      if (tab != null && identical(tab.session, session)) return i;
    }
    for (var i = 0; i < _store.sessions.length; i++) {
      if (_store.sessions[i].id == session.id) return i;
    }
    return -1;
  }

  /// Closes the tab that owns [session]. Returns false when it is dirty and
  /// [force] is false.
  bool closeSession(DocumentSession session, {bool force = false}) {
    final index = indexOfSession(session);
    if (index < 0) return true;
    return closeTab(index, force: force);
  }

  /// Mirrors the cached list into the workspace state the UI watches.
  void _syncRecent() {
    _setStore(state.copyWith(recentFiles: List<String>.of(_draft.recentFiles)));
  }

  void _dropRecent(String path) {
    final identity = _fileIdentity(path);
    final recent = _draft.recentFiles;
    final kept = [
      for (final item in recent)
        if (_fileIdentity(item) != identity) item,
    ];
    if (kept.length == recent.length) return;
    _cacheRecent(kept);
  }

  /// Closes a tab. Returns false when the caller should ask about unsaved
  /// changes first.
  bool closeTab(int index, {bool force = false}) {
    if (index < 0 || index >= _store.sessions.length) return true;
    final record = _store.sessions[index];
    final openingShell = record.loading || record.openError.isNotEmpty;
    final tab = _hosts[record.id];
    if (tab != null && tab.isDirty && !force) return false;
    if (index == _store.activeIndex && record.export.open) {
      endExport();
    }
    commandRuntime.removeTab(record.id);
    _hosts.remove(record.id);
    if (tab != null) {
      _selectionReveals.remove(tab)?.cancel();
      tab.removeListener(_onHostTick);
      ref.invalidate(documentTabNotifierProvider(record.id));
    }
    final sessions = [..._store.sessions]..removeAt(index);
    var nextActive = _store.activeIndex;
    if (sessions.isEmpty) {
      nextActive = -1;
    } else if (index < nextActive) {
      // A tab to the left disappeared; the active document did not move, so
      // its index has to follow it. Leaving the number alone would activate
      // whatever slid into this slot — usually the neighbour, not the drawing
      // the user was still looking at.
      nextActive -= 1;
    } else if (nextActive >= sessions.length) {
      nextActive = sessions.length - 1;
    }
    _setStore(_store.copyWith(sessions: sessions, activeIndex: nextActive));
    // The drawing that now owns the window can sit in another folder and carry
    // its own fonts. An empty active slot clears the drawing search root.
    unawaited(reloadShxFonts());
    // Closing the last real drawing leaves an empty window. A file that never
    // became a drawing should land back on the start page instead.
    if (openingShell && _store.sessions.isEmpty) openStartTab();
    return true;
  }

  void _discardIdleStartPages() {
    final keep = activeDrawing;
    for (var i = _store.sessions.length - 1; i >= 0; i--) {
      final tab = _hosts[_store.sessions[i].id];
      if (tab == null || !tab.isStartPage) continue;
      if (identical(tab, keep)) continue;
      closeTab(i, force: true);
    }
  }

  /// Closes every drawing except [keep], using the same Save / Don't save /
  /// Cancel path a single tab close uses.
  Future<bool> closeOtherTabs(DocumentTab keep) async {
    while (true) {
      DocumentTab? next;
      for (final tab in tabs) {
        if (!identical(tab, keep)) {
          next = tab;
          break;
        }
      }
      if (next == null) {
        activateTab(keep);
        return true;
      }
      activateTab(next);
      final result = await run('file.close');
      if (!result.isOk) return false;
    }
  }

  /// Closes every drawing. Returns false if the user cancelled a dirty prompt.
  Future<bool> closeAllTabs() async {
    while (_store.sessions.isNotEmpty) {
      final result = await run('file.close');
      if (!result.isOk) return false;
    }
    return true;
  }

  /// Copies the current selection into the drawing clipboard.
  ///
  /// The canvas shortcut uses this instead of [run], so an empty selection
  /// does not open a pick prompt or leave a command running.
  void copySelection() {
    final tab = activeDrawing;
    if (tab == null) return;
    final ids = tab.selection.ids.toList();
    if (ids.isEmpty) return;
    final base = ClipPayload.lowerLeftOf(tab.document, ids);
    final clip = ClipPayload.extract(tab.document, ids, basePoint: base);
    if (clip == null) return;
    clipboard.clip = clip;
    unawaited(clearClipboardPicture());
    tab.selection.clear();
    // The properties pane hears selectionEpoch. The canvas selection stroke
    // is painted from the tool overlay, which only rebuilds when the tool
    // controller notifies.
    tab.tools.requestRepaint();
  }

  // -------------------------------------------------------------------------
  // Command execution
  // -------------------------------------------------------------------------

  /// Runs a command interactively on [tab], or on the active drawing.
  ///
  /// Each drawing tab has its own command session. A new command cancels the
  /// previous one on the same tab only; another drawing keeps waiting for its
  /// own input.
  Future<CommandResult> run(
    String idOrAlias, {
    Map<String, Object?> args = const {},
    ChangeSource source = ChangeSource.user,
    DocumentTab? tab,
  }) async {
    final plan = _planCommandRun(
      idOrAlias,
      entry: _CommandEntry.interactive,
      args: args,
      source: source,
      requestedTab: tab,
    );
    if (plan.result != null) return plan.result!;
    if (plan.failure != null) {
      commandLine.writeError(plan.failure!);
      return CommandResult.failed(plan.failure!);
    }
    final target = plan.tab!;
    final result = await commandRuntime.run(
      descriptor: plan.descriptor!,
      session: plan.session!,
      tools: target.tools,
      args: plan.args!,
      source: source,
    );
    _report(plan.descriptor!, result, plan.session!.id);
    _rememberResult(result);
    return result;
  }

  /// Resolves one command run for either entry point.
  ///
  /// Both the interactive command line and headless callers take the same path
  /// through descriptor lookup, extension admission, the opening-shell and
  /// start-page rules, target selection and AI concurrency. The callers keep
  /// only what is genuinely different: how the input is built and how the
  /// result is reported.
  _CommandRunPlan _planCommandRun(
    String idOrAlias, {
    required _CommandEntry entry,
    Map<String, Object?> args = const {},
    ChangeSource source = ChangeSource.user,
    DocumentTab? requestedTab,
    DocumentSession? requestedSession,
    String? requestedTabName,
  }) {
    final descriptor = commandCatalog.findForExecution(idOrAlias);
    if (descriptor == null) {
      return _CommandRunPlan.failure('Unknown command: $idOrAlias');
    }
    final host = _isHostCommand(descriptor.id);
    if (entry == _CommandEntry.interactive && _store.assistantBusy && !host) {
      return _CommandRunPlan.failure(
        'The assistant is working. Stop it before starting a command.',
      );
    }
    if (entry != _CommandEntry.interactive) {
      final isExtensionCommand = descriptor.id.startsWith('extension.');
      final wantsExtension = entry == _CommandEntry.extension;
      if (isExtensionCommand != wantsExtension) {
        return _CommandRunPlan.failure(
          isExtensionCommand
              ? '${descriptor.id} cannot be called through runHeadless.'
              : 'Not a saved extension: $idOrAlias',
        );
      }
    }
    final taggedArgs = tagCommandArgs(args, descriptor.params);

    if (requestedTabName != null && requestedTabName.trim().isNotEmpty) {
      final found = findDrawing(requestedTabName);
      if (found == null) {
        return _CommandRunPlan.failure(
          drawingNotFoundMessage(requestedTabName),
        );
      }
      requestedSession = found.session;
    }

    final current = active;
    final openingShell = current != null && current.isOpeningShell;
    // An interactive run always guards against the shell. A headless caller
    // that named its own session is allowed to run on it.
    final shellBlocks =
        openingShell &&
        !host &&
        (entry == _CommandEntry.interactive || requestedSession == null);
    final wantsShell = shellBlocks && descriptor.id == 'file.close';
    if (shellBlocks && !wantsShell) {
      final message = current.loading
          ? 'Still opening ${current.title}.'
          : current.openError;
      return _CommandRunPlan.failure(message);
    }

    if (entry == _CommandEntry.interactive) {
      if (requestedTab == null && activeDrawing == null) {
        final message = _missingDocumentMessage(descriptor.id);
        if (message != null &&
            !(descriptor.id == 'file.close' && current != null)) {
          return _CommandRunPlan.failure(message);
        }
      }
      // Host commands that must not invent a leftover blank tab: file pickers
      // that the user can cancel, and settings, which has no document at all.
      // A start tab is reused for New, and promoted when a drawing command runs.
      final tab =
          requestedTab ??
          activeDrawing ??
          (wantsShell
              ? current
              : (host
                    ? (current ?? _transient())
                    : newDocument(title: 'Drawing1')));
      return _CommandRunPlan.target(
        descriptor: descriptor,
        args: taggedArgs,
        session: tab.session,
        tab: tab,
      );
    }

    // Headless close is answered from the shell itself, without asking a
    // command handler to close a document that never finished opening.
    if (wantsShell) {
      closeSession(current.session, force: true);
      return _CommandRunPlan.handled(const CommandResult.ok());
    }
    if (requestedSession == null && current?.isStartPage == true && !host) {
      newDocument();
    }
    final target =
        requestedSession ??
        activeDrawing?.session ??
        (host ? active?.session : null);
    if (target == null) {
      // New opens the first tab. List and activate only read the tab strip.
      // Extensions only touch files in their folder. All of them have to run
      // when the window is empty.
      if (_runsWithoutDocument(descriptor.id)) {
        return _CommandRunPlan.target(
          descriptor: descriptor,
          args: taggedArgs,
          session: _transient().session,
        );
      }
      return _CommandRunPlan.failure('No drawing is open');
    }
    if (source == ChangeSource.ai) {
      final running = commandRuntime.runningFor(target.id);
      if (running != null && descriptor.risk != CommandRisk.readOnly) {
        return _CommandRunPlan.failure(
          '$running is running. Stop it or wait before changing the drawing.',
        );
      }
    }
    return _CommandRunPlan.target(
      descriptor: descriptor,
      args: taggedArgs,
      session: target,
      tab: _hostForSession(target),
    );
  }

  /// Whether [id] can run when no drawing is open.
  static bool _runsWithoutDocument(String id) =>
      id == 'file.new' ||
      id == 'file.list' ||
      id == 'file.activate' ||
      id.startsWith('extensions.');

  DocumentTab? _hostForSession(DocumentSession session) {
    for (final tab in _hosts.values) {
      if (identical(tab.session, session)) return tab;
    }
    return null;
  }

  static bool _isHostCommand(String id) =>
      id == 'file.open' ||
      id == 'file.openRecent' ||
      id == 'file.new' ||
      id == 'file.list' ||
      id == 'file.activate' ||
      id == 'workbench.preferences' ||
      id.startsWith('extensions.');

  /// Save and close have nowhere to act when the last tab is already gone.
  /// Inventing a blank drawing just so the command can run would leave that
  /// tab behind — or, for close, create one only to destroy it.
  static String? _missingDocumentMessage(String id) {
    switch (id) {
      case 'file.save':
      case 'file.saveAs':
        return 'There is no drawing to save.';
      case 'file.close':
        return 'There is no drawing to close.';
      default:
        return null;
    }
  }

  /// Cancels whatever is running, as Escape does.
  ///
  /// Escape has to mean the same thing everywhere — abandon the current
  /// command, an in-flight grip or window drag, or the selection — so it is
  /// one method rather than a behaviour each widget reimplements. The window
  /// itself is never part of that: Escape must not restore a maximised frame.
  /// An open export stays up. Leave the pane from the status cancel or by
  /// switching panels. Switching panels hides this drawing's pane and keeps
  /// its format, scope, and region.
  void cancelActive() {
    final tab = active;
    if (tab != null && tab.viewport.revertInteraction()) return;
    if (tab != null && tab.tools.cancelGesture()) return;
    if (commandLine.isAwaitingInput) {
      commandLine.cancelPending();
      return;
    }
    tab?.tools.cancel();
  }

  /// Re-validates the command hub's text for the active tab.
  void updateInputText(String text) {
    final id = _store.activeSessionId;
    if (id == null) return;
    promptControlsFor(id)?.updateQuery(text);
  }

  /// Mirrors text the field already shows, such as a prefill, into the prompt.
  ///
  /// Unlike [updateInputText] this does not open the candidate list: a
  /// prefilled value should still look like an untouched step.
  void syncInputText(String text) {
    final id = _store.activeSessionId;
    if (id == null) return;
    promptControlsFor(id)?.syncText(text);
  }

  /// Asks for an existing name from the hub outside a running command.
  ///
  /// Form commands use this for their first step: the block or layer picker
  /// is the same candidate input a command would use, and the form opens only
  /// after the name is accepted. Returns null on cancel or when another prompt
  /// already owns the tab.
  Future<String?> promptExistingName({
    required String message,
    required InputCandidates candidates,
    String? Function(String raw)? rejectMessage,
  }) async {
    final tab = active;
    if (tab == null || tab.isStartPage || tab.isOpeningShell) return null;
    final id = tab.session.id;
    if (promptControlsFor(id) != null) return null;

    final state = CommandPromptState(
      inputId: '$id#transient${_nextTransientPromptId++}',
    );
    final entry = PendingEntry(
      message: message,
      kind: CommandPromptKind.text,
      completer: Completer<Object?>(),
      candidates: candidates,
      rejectMessage: (raw) =>
          candidates.match(raw) == null && !candidates.allowFreeText
          ? (rejectMessage?.call(raw) ??
                l10nForLanguage(locale).candidate_no_match_for(raw))
          : null,
      accept: (raw) {
        final matched = candidates.match(raw);
        if (matched != null) return matched.value;
        final text = raw.trim();
        if (candidates.allowFreeText && text.isNotEmpty) return text;
        return null;
      },
    )..state = state;
    state.openPrompt(
      CommandPromptView(message: entry.message, kind: entry.prompt.kind),
    );
    final prefill = candidates.initialValue ?? '';
    state
      ..bindAcceptance((text) => entry.accept(text) != null)
      ..begin(
        candidates: candidates,
        text: prefill,
        canAccept: entry.accept(prefill) != null,
      );
    if (prefill.isNotEmpty) commandLine.offerInput(prefill);
    _transientPromptState = state;
    _transientPromptTab = id;
    // The form was opened from a menu or panel, so the field does not have
    // focus and typing would go nowhere until a click.
    requestCommandFocus();
    try {
      final value = await commandLine.request(entry, tabId: id);
      return value is String ? value : null;
    } on CommandCancelled {
      return null;
    } finally {
      if (identical(_transientPromptState, state)) {
        _transientPromptState = null;
        _transientPromptTab = null;
      }
      state.dispose();
    }
  }

  /// Accepts the current prompt without touching the keyboard.
  ///
  /// A selection prompt completes with the live selection, exactly as Enter
  /// does. A prompt that explicitly allows an empty answer is submitted as
  /// such.
  bool acceptActivePrompt() {
    if (commandLine.finishPending()) return true;
    if (commandLine.pending?.allowEmpty == true) {
      commandLine.submit('');
      return true;
    }
    return false;
  }

  /// Drops the last point of a continuous point step.
  ///
  /// LINE, PLINE, SPLINE and LEADER list Undo while they collect points;
  /// Backspace is the quick way to reach it once the key no longer edits text.
  /// Returns whether an Undo keyword was waiting, so the key router can leave
  /// keys alone on steps that have nothing to drop.
  bool undoPoint() {
    final entry = commandLine.pending;
    if (entry == null) return false;
    String? undo;
    for (final keyword in entry.keywords) {
      if (keyword.toLowerCase() == 'undo') {
        undo = keyword;
        break;
      }
    }
    if (undo == null) return false;
    final remaining = commandLine.submit(undo);
    if (remaining != null) submitCommandLine(remaining);
    return true;
  }

  /// Runs a command non-interactively from a supplied argument map.
  ///
  /// This is the path extensions and AI tool calls take: identical command
  /// implementations, but every prompt is answered from [args] and an
  /// unanswerable prompt is an error instead of a hang. Headless runs never
  /// fall back to the current selection. An AI write while a person is in a
  /// command is refused; a missing point on an AI run hands off to the
  /// crosshair instead of cancelling. A saved extension is refused; chat and MCP
  /// use [runExtension], and the command line uses [run].
  Future<CommandResult> runHeadless(
    String idOrAlias, {
    Map<String, Object?> args = const {},
    ChangeSource source = ChangeSource.extension,
    DocumentSession? session,
    String? tab,
    void Function(String message)? log,
  }) => _runWithArguments(
    idOrAlias,
    args: args,
    source: source,
    session: session,
    tab: tab,
    log: log,
    isExtension: false,
  );

  /// Runs one saved script, `extension.<name>`, from supplied arguments.
  ///
  /// Chat and MCP run a saved script here. The command line uses [run].
  /// [runHeadless] refuses the same id, and a snippet cannot `commands.execute` it.
  Future<CommandResult> runExtension(
    String idOrAlias, {
    Map<String, Object?> args = const {},
    ChangeSource source = ChangeSource.extension,
    DocumentSession? session,
    String? tab,
    void Function(String message)? log,
  }) => _runWithArguments(
    idOrAlias,
    args: args,
    source: source,
    session: session,
    tab: tab,
    log: log,
    isExtension: true,
  );

  Future<CommandResult> _runWithArguments(
    String idOrAlias, {
    Map<String, Object?> args = const {},
    ChangeSource source = ChangeSource.extension,
    DocumentSession? session,
    String? tab,
    void Function(String message)? log,
    required bool isExtension,
  }) async {
    final plan = _planCommandRun(
      idOrAlias,
      entry: isExtension ? _CommandEntry.extension : _CommandEntry.headless,
      args: args,
      source: source,
      requestedSession: session,
      requestedTabName: tab,
    );
    if (plan.result != null) return plan.result!;
    if (plan.failure != null) return CommandResult.failed(plan.failure!);
    final descriptor = plan.descriptor!;
    final target = plan.session!;
    final taggedArgs = plan.args!;
    InteractiveCommandInput? handed;
    CommandController? handedSession;
    try {
      final result = await commands.run(
        descriptor.id,
        args: taggedArgs,
        source: source,
        contextBuilder: (each) {
          final commandArgs = CommandArgs(taggedArgs);
          final argsInput = HeadlessCommandInput(
            args: commandArgs,
            params: each.params,
            log: log ?? commandLine.write,
          );
          final CommandInput input;
          if (source == ChangeSource.ai) {
            input = FallbackCommandInput(
              primary: argsInput,
              fallbackOf: () {
                final host = _tabForSession(target);
                handed = InteractiveCommandInput(
                  sessionId: target.id,
                  tools: host.tools,
                  commandLine: commandLine,
                  args: commandArgs,
                  params: each.params,
                  controller: commandRuntime.controllerFor(target.id),
                );
                handedSession = commandRuntime.attach(
                  descriptor: descriptor,
                  session: target,
                  tools: host.tools,
                  input: handed!,
                  source: source,
                );
                return handed!;
              },
            );
          } else {
            input = argsInput;
          }
          return CommandContext(
            session: target,
            args: commandArgs,
            input: input,
            services: this,
            source: source,
            commandId: each.id,
          );
        },
      );
      _notifySkippedLocks(result);
      _rememberResult(result);
      return result;
    } finally {
      final ownsHandoff =
          handedSession != null && identical(handedSession!.input, handed);
      if (ownsHandoff) {
        handed?.cancel();
        commandRuntime.end(handedSession!);
      }
    }
  }

  DocumentTab _tabForSession(DocumentSession session) {
    for (final tab in _hosts.values) {
      if (identical(tab.session, session)) return tab;
    }
    return activeDrawing ?? active!;
  }

  /// Surfaces a locked-layer refusal from a headless run.
  ///
  /// AI, MCP and scripts see the command result themselves, but the person
  /// watching the drawing still needs one notice saying why nothing moved.
  void _notifySkippedLocks(CommandResult result) {
    final data = result.data;
    final skipped = data?['skipped'];
    if (skipped is! List || skipped.isEmpty) return;
    final rawLayers = data?['lockedLayers'];
    final layers = [
      if (rawLayers is List)
        for (final layer in rawLayers)
          if (layer is String && layer.isNotEmpty) layer,
    ];
    notify(
      l10nForLanguage(
        locale,
      ).skipped_locked_objects(skipped.length, layers.join(', ')),
      isError: result.isFailed,
    );
  }

  void _rememberResult(CommandResult result) {
    final change = result.transaction?.change;
    var created = change?.added ?? const <int>[];
    final modified = change?.modified ?? const <int>[];
    if (created.isEmpty) {
      created = _idsFromData(result.data);
    }
    if (created.isEmpty && modified.isEmpty) return;
    _setStore(
      _store.copyWith(
        lastCreatedIds: created.isNotEmpty
            ? List<int>.unmodifiable(created)
            : _store.lastCreatedIds,
        lastModifiedIds: modified.isNotEmpty
            ? List<int>.unmodifiable(modified)
            : _store.lastModifiedIds,
      ),
    );
  }

  static List<int> _idsFromData(Map<String, Object?>? data) {
    final raw = data?['ids'];
    if (raw is! List) return const [];
    return [
      for (final item in raw)
        if (item is int) item else if (item is num) item.toInt(),
    ];
  }

  /// Executes a line typed at the command line.
  Future<CommandResult?> submitCommandLine(String raw) async {
    final text = raw.trim();
    if (text.isEmpty) {
      // Enter on an empty line repeats this tab's last command, as AutoCAD
      // does. Another drawing's last command must not leak in here.
      final activeId = _store.activeSessionId;
      final last = activeId == null
          ? null
          : commandRuntime.lastCommandFor(activeId);
      if (last == null) return null;
      return run(last);
    }
    final find = textSearchCommand(text);
    if (find != null) {
      final tab = active;
      if (tab != null && !tab.isStartPage && !tab.isOpeningShell) {
        tab.textSearch.request(query: find.isEmpty ? null : find);
      }
      return null;
    }
    final parsed = commandCatalog.parseCommandLine(text);
    if (parsed == null) return null;
    if (!parsed.isResolved) {
      commandLine.writeError('Unknown command: ${parsed.verb}');
      return CommandResult.failed('Unknown command: ${parsed.verb}');
    }
    return run(parsed.descriptor!.id, args: parsed.args);
  }

  void _report(
    CommandDescriptor descriptor,
    CommandResult result,
    String sessionId,
  ) {
    switch (result.status) {
      case CommandStatus.ok:
        if (result.message.isEmpty) return;
        commandLine.writeSuccess(result.message);
        _showOutcome(sessionId, result.message, isError: false);
      case CommandStatus.cancelled:
        commandLine.write('*Cancel*', level: HistoryLevel.warning);
      case CommandStatus.failed:
        final message = '${descriptor.title}: ${result.message}';
        // The result line is the top guide's copy; history keeps its own.
        commandLine.writeError(message);
        _showOutcome(sessionId, message, isError: true);
    }
  }

  void _showOutcome(String sessionId, String message, {required bool isError}) {
    if (_commandOutcomes.isClosed) return;
    _commandOutcomes.add(
      CommandOutcomeNotice(
        sessionId: sessionId,
        message: message,
        isError: isError,
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Drafting settings
  // -------------------------------------------------------------------------

  Set<SnapMode> _restoreSnapModes() {
    final saved = _draft.snapModes;
    if (saved.isEmpty) return {...SnapMode.defaults};
    return {for (final name in saved) ?SnapMode.parse(name)};
  }

  void toggleSnapMode(SnapMode mode) {
    if (!snapEngine.modes.remove(mode)) snapEngine.modes.add(mode);
    _persistSnapModes();
    _syncDrafting();
  }

  void resetSnapModes() {
    snapEngine.modes = {...SnapMode.defaults};
    _persistSnapModes();
    _syncDrafting();
  }

  void _persistSnapModes() {
    _saveDraft(
      _draft.copyWith(
        snapModes: [for (final each in snapEngine.modes) each.name],
      ),
    );
  }

  void _syncDrafting() {
    _setStore(
      state.copyWith(
        snapEnabled: snapEngine.enabled,
        ortho: snapEngine.tracking.ortho,
        polar: snapEngine.tracking.polar,
        snapModes: [for (final mode in snapEngine.modes) mode.name],
      ),
    );
  }

  void setSnapEnabled(bool value) {
    snapEngine.enabled = value;
    _saveDraft(_draft.copyWith(snapEnabled: value));
    _syncDrafting();
  }

  void setOrtho(bool value) {
    snapEngine.tracking = snapEngine.tracking.copyWith(ortho: value);
    _saveDraft(_draft.copyWith(ortho: value));
    _syncDrafting();
  }

  void setPolar(bool value) {
    snapEngine.tracking = snapEngine.tracking.copyWith(polar: value);
    _saveDraft(_draft.copyWith(polar: value));
    _syncDrafting();
  }

  void setShowGrid(bool value) {
    _saveDraft(_draft.copyWith(showGrid: value));
    snapEngine.snapToGrid = value;
    final session = _store.active;
    if (session != null && session.showGrid != value) {
      _replaceSession(session.id, (record) => record.copyWith(showGrid: value));
      return;
    }
  }

  void setPolarIncrement(double radians) {
    snapEngine.tracking = snapEngine.tracking.copyWith(polarIncrement: radians);
    _saveDraft(_draft.copyWith(polarIncrement: radians));
  }

  /// Adds [path] to the front of the recent list, ignoring a blank path.
  void _rememberRecent(String path) {
    final trimmed = path.trim();
    if (trimmed.isEmpty) return;
    final existing = [..._draft.recentFiles]
      ..remove(trimmed)
      ..insert(0, trimmed);
    while (existing.length > maxRecentFiles) {
      existing.removeLast();
    }
    _cacheRecent(existing);
  }

  /// Recent paths stay in the in-memory draft: opening or saving a drawing is
  /// not worth a settings write. [flushRecentFiles] persists them on exit.
  void _cacheRecent(List<String> recent) {
    _draft = _draft.copyWith(recentFiles: recent);
    _syncRecent();
  }

  /// Persists the cached recent list, plus any other pending settings, once
  /// when the window closes.
  Future<void> flushSettings() async {
    _drawing.save(_draft);
    await ref.read(settingsProvider).flush();
  }

  void _saveDraft(DrawingModel next) {
    _draft = next;
    _drawing.save(next);
  }

  SelectionTool _selectionTool() {
    return SelectionTool.localized(
      idlePromptOf: () => l10nForLanguage(locale).prompt_idle_select,
      stretchPromptOf: () =>
          l10nForLanguage(locale).prompt_specify_stretch_point,
      selectedViewportPromptOf: () =>
          l10nForLanguage(locale).prompt_selected_viewport,
      describeObject: (entity) => l10nForLanguage(
        locale,
      ).prompt_selected_object(entity.displayId, entity.props.layer),
      describeCount: (count) =>
          l10nForLanguage(locale).prompt_objects_selected(count),
    );
  }

  // -------------------------------------------------------------------------
  // CommandServices
  // -------------------------------------------------------------------------

  @override
  void notify(String message, {bool isError = false}) {
    final notices = [
      ..._store.notices,
      NoticeModel(message, isError: isError, at: DateTime.now()),
    ];
    while (notices.length > 32) {
      notices.removeAt(0);
    }
    commandLine.write(
      message,
      level: isError ? HistoryLevel.error : HistoryLevel.normal,
    );
    _setStore(_store.copyWith(notices: notices));
  }

  void dismissNotice(NoticeModel notice) {
    _setStore(
      _store.copyWith(
        notices: [
          for (final each in _store.notices)
            if (each != notice) each,
        ],
      ),
    );
  }

  @override
  void zoomTo(Bounds2? bounds) {
    final tab = active;
    if (tab == null) return;
    final left = _viewOcclusion.left;
    final right = _viewOcclusion.right;
    if (bounds == null) {
      tab.viewport.zoomToExtents(
        tab.document,
        insetLeft: left,
        insetRight: right,
      );
      return;
    }
    tab.viewport.zoomTo(bounds, insetLeft: left, insetRight: right);
  }

  /// Pans a text hit to the middle of the visible canvas. Zoom stays put.
  void frameText(Bounds2 bounds) {
    final tab = active;
    if (tab == null || bounds.isEmpty || !bounds.isFinite) return;
    tab.viewport.centerInHole(
      bounds.center,
      insetLeft: _viewOcclusion.left,
      insetRight: _viewOcclusion.right,
    );
  }

  @override
  void zoomBy(double factor) => active?.viewport.zoomAtCenter(factor);

  @override
  void panTo(Vec2 center) => active?.viewport.centerOn(center);

  void holdHighlightsOn(String sessionId, List<int> ids) {
    WorkspaceSessionModel? record;
    for (final session in _store.sessions) {
      if (session.id == sessionId) record = session;
    }
    if (record == null) return;
    if (_sameIds(record.heldIds, ids)) return;
    _replaceSession(
      sessionId,
      (session) => session.copyWith(heldIds: List<int>.unmodifiable(ids)),
    );
  }

  void flashHighlightsOn(String sessionId, List<int> ids) {
    _flashTimer?.cancel();
    WorkspaceSessionModel? record;
    for (final session in _store.sessions) {
      if (session.id == sessionId) record = session;
    }
    if (record == null) return;
    _replaceSession(sessionId, (session) => session.copyWith(flashIds: ids));
    if (ids.isEmpty) return;
    _flashTimer = Timer(const Duration(milliseconds: 700), () {
      _replaceSession(
        sessionId,
        (session) => session.copyWith(flashIds: const []),
      );
    });
  }

  @override
  void holdView() => active?.viewport.holdView();

  @override
  bool restoreHeldView() => active?.viewport.restoreHeldView() ?? false;

  @override
  void dropHeldView() => active?.viewport.dropHeldView();

  @override
  void invalidate() => active?.invalidateAll();

  @override
  void revealPanel(String panelId) {
    if (!_panelReveals.isClosed) _panelReveals.add(panelId);
  }

  @override
  void openExport({String? format, String? scope}) {
    beginExport(
      format: format == null ? null : ExportFormat.tryParse(format),
      scope: scope == null ? null : ExportScope.tryParse(scope),
    );
  }

  /// Opens this drawing's export pane.
  ///
  /// Omitted [format] and [scope] keep the choices already stored on the
  /// drawing. A pane that is already open changes only the values passed in.
  void beginExport({ExportFormat? format, ExportScope? scope}) {
    final session = _activeDrawing;
    if (session == null) return;
    final export = session.export;
    if (export.open) {
      if (format == null && scope == null) return;
      _setExport(
        session.id,
        export.copyWith(
          format: format ?? export.format,
          scope: scope ?? export.scope,
        ),
      );
      return;
    }
    final layout = ref.read(layoutNotifierProvider);
    if (!layout.sidebarOpen) {
      ref.read(layoutNotifierProvider.notifier).setSidebarOpen(true);
    }
    // A suspended pane already recorded whether the sidebar was open.
    // Sampling again would forget that the pane itself opened it.
    final sidebarWasOpen = export.sidebarWasOpen ? layout.sidebarOpen : false;
    _setExport(
      session.id,
      export.copyWith(
        open: true,
        format: format ?? export.format,
        scope: scope ?? export.scope,
        sidebarWasOpen: sidebarWasOpen,
      ),
    );
  }

  /// Hides the pane. Format, scope, and the region stay on this drawing.
  void suspendExport() {
    final session = _activeDrawing;
    if (session == null || !session.export.open) return;
    _setExport(session.id, session.export.copyWith(open: false));
  }

  void updateExport({
    ExportFormat? format,
    ExportScope? scope,
    ExportWindowModel? window,
  }) {
    final session = _activeDrawing;
    if (session == null) return;
    var next = session.export;
    if (format != null) next = next.copyWith(format: format);
    if (scope != null) next = next.copyWith(scope: scope);
    if (window != null) next = next.copyWith(window: window);
    if (next == session.export) return;
    _setExport(session.id, next);
  }

  /// A cleared selection cannot stay the export window.
  void reframeExport() {
    final session = _activeDrawing;
    final tab = active;
    if (session == null || tab == null || !session.export.open) return;
    if (session.export.scope == ExportScope.selection &&
        tab.session.selection.isEmpty) {
      updateExport(scope: ExportScope.extents);
    }
  }

  /// Closes the pane and drops the region. Format and scope stay.
  void endExport() {
    final session = _activeDrawing;
    if (session == null || !session.export.open) return;
    final sidebarWasOpen = session.export.sidebarWasOpen;
    _setExport(
      session.id,
      session.export.copyWith(open: false, window: null, sidebarWasOpen: true),
    );
    if (!sidebarWasOpen) {
      ref.read(layoutNotifierProvider.notifier).setSidebarOpen(false);
    }
  }

  WorkspaceSessionModel? get _activeDrawing {
    final session = _store.active;
    if (session == null ||
        session.isStartPage ||
        session.loading ||
        session.openError.isNotEmpty) {
      return null;
    }
    return session;
  }

  void _setExport(String id, ExportStateModel export) {
    _replaceSession(id, (session) => session.copyWith(export: export));
  }

  @override
  ShxFontTable shxFontsFor(DocumentSession session) =>
      ref.read(shxFontsNotifierProvider.notifier).tableFor();

  @override
  Future<ShxFontTable> loadShxFontsFor(DocumentSession session) =>
      ref.read(shxFontsNotifierProvider.notifier).loadTableFor();

  /// Rescans the FanCAD font library for the drawing that is active now.
  ///
  /// [ShxFontsNotifier] owns the library scan; this method feeds it the drawing
  /// and the faces its STYLE table references, then drops the text caches of
  /// every open tab.
  ///
  /// Not called from the constructor: headless tests must not walk the disk.
  Future<void> reloadShxFonts() async {
    if (_disposed) return;
    // A first-launch rebuild may still be copying faces; reporting them
    // missing now would ask the user to import a folder that is already
    // selected and about to arrive.
    await ref.read(fontsNotifierProvider.notifier).ready;
    if (_disposed) return;
    final tab = _hosts.isEmpty ? null : active;
    final required = _requiredShxFamilies(tab);
    final status = await ref
        .read(shxFontsNotifierProvider.notifier)
        .reload(
          drawingPath: tab?.filePath ?? '',
          requiredMain: required.main,
          requiredBig: required.big,
        );
    if (_disposed) return;
    _reportMissingShx(status);
    unawaited(_maybePromptMissingShx(status));
  }

  /// STYLE fonts of [tab] that only an SHX face can draw.
  ({List<String> main, List<String> big}) _requiredShxFamilies(
    DocumentTab? tab,
  ) {
    final main = <String>[];
    final big = <String>[];
    final document = tab?.document;
    if (document == null) return (main: main, big: big);
    for (final style in document.textStyles.values) {
      final family = style.fontFamily.trim();
      if (style.isShxFont) _addFamily(main, family);
      final bigFont = style.bigFontFamily.trim();
      if (bigFont.isNotEmpty) _addFamily(big, bigFont);
    }
    return (main: main, big: big);
  }

  static void _addFamily(List<String> list, String family) {
    final key = ShxFontTable.normalizeFamily(family);
    if (list.any((item) => ShxFontTable.normalizeFamily(item) == key)) return;
    list.add(family);
  }

  String? _missingNotice;

  /// Drawings whose missing fonts were already looked up, including the ones
  /// no discovered folder could supply. Without the negative entries a tab
  /// switch would re-list every candidate folder.
  final Set<String> _shxCheckedDrawings = {};

  /// Tells the user once per drawing why its text changed face.
  void _reportMissingShx(ShxFontsModel status) {
    if (status.missingMainFonts.isEmpty) {
      _missingNotice = null;
      return;
    }
    final key = '${status.drawingPath}|${status.missingMainFonts.join(',')}';
    if (key == _missingNotice) return;
    _missingNotice = key;
    commandLine.write(
      'Missing SHX fonts: ${status.missingMainFonts.join(', ')}. '
      'Add the CAD Fonts folder in Settings > Fonts.',
      level: HistoryLevel.warning,
    );
  }

  Future<void> _maybePromptMissingShx(ShxFontsModel status) async {
    if (_disposed || _shxFontPrompts.isClosed || !_shxFontPrompts.hasListener) {
      return;
    }
    final missing = <String>[
      ...status.missingMainFonts,
      for (final font in status.missingBigFonts)
        if (!status.missingMainFonts.any(
          (item) =>
              ShxFontTable.normalizeFamily(item) ==
              ShxFontTable.normalizeFamily(font),
        ))
          font,
    ];
    if (missing.isEmpty) return;
    final drawingKey = status.drawingPath ?? '';
    final promptKey = '$drawingKey|${missing.join(',')}';
    if (_shxCheckedDrawings.contains(promptKey)) return;
    // The set is a per-session memory of what was already asked; dropping it
    // wholesale is cheaper than an LRU and never loses a live prompt.
    if (_shxCheckedDrawings.length >= 64) _shxCheckedDrawings.clear();
    _shxCheckedDrawings.add(promptKey);
    final candidates = await ref
        .read(fontsNotifierProvider.notifier)
        .matchDiscoveredForMissing(missing);
    if (_disposed || _shxFontPrompts.isClosed || candidates.isEmpty) return;
    _shxFontPrompts.add(
      ShxFontPromptModel(
        drawingPath: drawingKey,
        missingFonts: missing,
        candidates: candidates,
      ),
    );
  }

  /// Statistics for [session], without bringing its tab forward.
  ///
  /// Counts and the camera only. Picked geometry stays on `query.selection`,
  /// and entity totals stay on `query.summary`.
  @override
  Map<String, Object?> describeSession(DocumentSession session) {
    final tab = _tabFor(session);
    Map<String, Object?>? viewport;
    if (tab != null) {
      viewport = _describedView(tab.viewport.viewport);
    }
    final path = tab?.filePath?.trim() ?? '';
    final running = commandRuntime.runningFor(session.id)?.trim() ?? '';
    final prompt = commandLine.pendingFor(session.id)?.message.trim() ?? '';
    final input = commandRuntime.inputFor(session.id);
    final collected =
        input?.collectedPointCount ??
        (state.activeSessionId == session.id ? state.collectedPointCount : 0);
    final modes = [for (final mode in snapEngine.modes) mode.name]..sort();
    return {
      'drawingId': session.id,
      'title': tab?.title ?? session.id,
      if (path.isNotEmpty) 'path': path,
      'selectionCount': session.selection.ids.length,
      'viewport': viewport,
      'snapEnabled': snapEngine.enabled,
      'snapModes': modes,
      'ortho': snapEngine.tracking.ortho,
      'polar': snapEngine.tracking.polar,
      'grid': tab?.showGrid ?? true,
      if (running.isNotEmpty) 'runningCommand': running,
      if (prompt.isNotEmpty) 'prompt': prompt,
      if (collected > 0) 'collectedPointCount': collected,
      'lastCreatedIds': [...state.lastCreatedIds.take(32)],
      'lastModifiedIds': [...state.lastModifiedIds.take(32)],
    };
  }

  /// The tab behind [session], or null when it is not hosted here.
  DocumentTab? _tabFor(DocumentSession session) {
    for (final host in _hosts.values) {
      if (identical(host.session, session)) return host;
    }
    return null;
  }

  @override
  Map<String, Object?> describeRender(DocumentSession session) {
    final tab = _tabFor(session);
    if (tab == null) return const {};
    return {
      'drawingId': session.id,
      'viewport': _describedView(tab.viewport.viewport),
      'render': tab.renderDiagnostics.toJson(),
      'frame': tab.frameTiming.stats.toJson(),
    };
  }

  @override
  void resetRenderStats(DocumentSession session, {bool regen = true}) {
    final tab = _tabFor(session);
    if (tab == null) return;
    tab.frameTiming.clear();
    if (regen) tab.invalidateAll();
  }

  @override
  String drawingTitle(DocumentSession session) {
    final tab = tabForSession(session);
    return tab?.title ?? session.id;
  }

  @override
  String? drawingPath(DocumentSession session) =>
      tabForSession(session)?.filePath;

  @override
  bool drawingIsDirty(DocumentSession session) =>
      tabForSession(session)?.isDirty ?? session.isDirty;

  @override
  String? maximizedLayout(DocumentSession session) =>
      tabForSession(session)?.maximizedLayoutName;

  @override
  int? maximizedViewport(DocumentSession session) =>
      tabForSession(session)?.maximizedViewportIndex;

  @override
  void setMaximizedViewport(
    DocumentSession session, {
    String? layout,
    int? index,
  }) {
    final tab = tabForSession(session);
    if (tab == null) return;
    tab.maximizedLayoutName = layout;
    tab.maximizedViewportIndex = index;
  }

  @override
  Map<String, Object?> describeView() {
    final tab = active;
    if (tab == null) return const {};
    return _describedView(tab.viewport.viewport);
  }

  /// Camera centre and scale of the full canvas, with [visible] and [size]
  /// cropped to the interval the side panes do not cover.
  Map<String, Object?> _describedView(CadViewport view) {
    final left = _viewOcclusion.left;
    final right = _viewOcclusion.right;
    final box = view.visibleThrough(left: left, right: right);
    final width = math.max(0.0, view.size.width - left - right);
    final frame = view.visibleBounds;
    return {
      'center': [view.center.x, view.center.y],
      'scale': view.scale,
      'size': [width, view.size.height],
      if (box.isNotEmpty) 'visible': [box.minX, box.minY, box.maxX, box.maxY],
      if (frame.isNotEmpty)
        'frame': [frame.minX, frame.minY, frame.maxX, frame.maxY],
    };
  }

  @override
  Future<bool> requestApproval(String title, String details) =>
      requestApprovalFor(title, details, const []);

  /// Asks for approval with the affected entities highlighted.
  ///
  /// With nobody listening — a headless run, a test, a window that has not
  /// mounted yet — the answer is no. An unanswerable question must not hang the
  /// command that asked it, and defaulting a destructive operation to "yes"
  /// because no one was watching would be worse than refusing.
  Future<bool> requestApprovalFor(
    String title,
    String details,
    List<int> highlightIds,
  ) {
    if (_approvals.isClosed || !_approvals.hasListener) {
      commandLine.write(
        'Declined without asking (no approval UI): $title',
        level: HistoryLevel.warning,
      );
      return Future.value(false);
    }
    final request = ApprovalRequestModel(
      title: title,
      details: details,
      highlightIds: highlightIds,
    );
    _setStore(_store.copyWith(approval: request));
    final pending = PendingApproval(request);
    _approvals.add(pending);
    return pending.decision.whenComplete(() {
      if (identical(_store.approval, request)) {
        _setStore(_store.copyWith(approval: null));
      }
    });
  }

  void dispose() => _teardown();

  void _teardown() {
    if (_disposed) return;
    _flashTimer?.cancel();
    _disposed = true;
    for (final tab in _hosts.values) {
      tab.removeListener(_onHostTick);
      ref.invalidate(documentTabNotifierProvider(tab.session.id));
    }
    for (final sub in _selectionReveals.values) {
      sub.cancel();
    }
    _selectionReveals.clear();
    if (_transientTab != null) {
      ref.invalidate(documentTabNotifierProvider('transient'));
      _transientTab = null;
    }
    _hosts.clear();
    if (!_approvals.isClosed) _approvals.close();
    if (!_panelReveals.isClosed) _panelReveals.close();
    if (!_shxFontPrompts.isClosed) _shxFontPrompts.close();
    if (!_textEditRequests.isClosed) _textEditRequests.close();
    if (!_attributeEditRequests.isClosed) _attributeEditRequests.close();
    if (!_hatchEditRequests.isClosed) _hatchEditRequests.close();
    if (!_commandFocusRequests.isClosed) _commandFocusRequests.close();
    if (!_commandOutcomes.isClosed) _commandOutcomes.close();
  }

  static bool _sameDrawingFile(String? existing, String incoming) {
    if (existing == null || existing.isEmpty) return false;
    if (existing == incoming) return true;
    return _fileIdentity(existing) == _fileIdentity(incoming);
  }

  /// The on-disk identity of [path], so `/tmp/a.dxf` and a symlink to it match.
  static String _fileIdentity(String path) {
    final file = File(path);
    try {
      if (file.existsSync()) {
        return file.resolveSymbolicLinksSync();
      }
    } on FileSystemException {
      // Missing files and dangling links still need a stable comparison key.
    }
    return p.normalize(file.absolute.path);
  }
}

/// The entry point a command run came through.
enum _CommandEntry {
  /// A person typed or clicked it on a drawing tab.
  interactive,

  /// A script, AI tool call, MCP request or test supplied arguments.
  headless,

  /// One saved `extension.<name>` script.
  extension,
}

/// Where one command run should execute, or why it cannot.
class _CommandRunPlan {
  _CommandRunPlan.target({
    required this.descriptor,
    required this.args,
    required this.session,
    this.tab,
  }) : failure = null,
       result = null;

  _CommandRunPlan.failure(this.failure)
    : descriptor = null,
      args = null,
      session = null,
      tab = null,
      result = null;

  _CommandRunPlan.handled(this.result)
    : descriptor = null,
      args = null,
      session = null,
      tab = null,
      failure = null;

  final CommandDescriptor? descriptor;
  final Map<String, Object?>? args;
  final DocumentSession? session;

  /// The tab that owns [session] when the plan has one.
  final DocumentTab? tab;

  /// Why the run cannot start, shown to the caller.
  final String? failure;

  /// A result the planner answered itself, such as closing an opening shell.
  final CommandResult? result;
}

/// The workspace service. Prefer [WorkspaceNotifier] at new call sites.
typedef Workspace = WorkspaceNotifier;

/// One open drawing, with everything that is per-tab rather than per-app.
///
/// A tab bundles the three controllers that have to agree about which drawing
/// is being looked at: the document session (content and undo), the viewport
/// (camera) and the tool controller (interaction). Keeping them together is
/// what makes switching tabs a single assignment rather than a resynchronisation
/// of three independent pieces of state.
///
/// [state] is only the tool prompt. Pan and tool frames tick [Listenable]
/// listeners and must not write Riverpod state.
@Riverpod(keepAlive: true)
class DocumentTabNotifier extends _$DocumentTabNotifier implements Listenable {
  @override
  DocumentTabModel build(String sessionId) {
    ref.onDispose(_teardown);
    return const DocumentTabModel();
  }

  CadEngine? _engine;
  ViewportController? _viewport;
  ToolController? _tools;
  bool _attached = false;
  bool _tornDown = false;

  /// Drawing, tessellation and hit testing for this tab. Kept here rather than
  /// on the canvas widget so swapping the widget does not throw the flattened
  /// list away, and so picking can replay what was drawn.
  final CanvasRenderer renderer = CanvasRenderer();
  final FrameTimingTracker frameTiming = FrameTimingTracker();
  final _TabTicks _ticks = _TabTicks();

  /// Canvas text search for this tab. Not written to settings.
  final TextSearchSignal textSearch = TextSearchSignal();

  WorkspaceSessionModel _unbound = const WorkspaceSessionModel(id: '');
  WorkspaceSessionModel Function()? _readRecord;
  void Function(WorkspaceSessionModel Function(WorkspaceSessionModel))?
  _writeRecord;

  StreamSubscription<DocumentChange>? _changeSubscription;
  StreamSubscription<Set<int>>? _selectionSubscription;

  /// Set by the workbench so a document change can drop the right cached
  /// geometry.
  ///
  /// The flattened list lives on the renderer; this hook is how a session
  /// change reaches it without the tab holding a widget State.
  void Function(DocumentChange change)? onGeometryInvalidated;

  /// Paper layout and viewport left by VPMAX so VPMIN can restore the sheet.
  String? maximizedLayoutName;
  int? maximizedViewportIndex;

  /// Sidebar filter text for this drawing, keyed by panel id.
  ///
  /// Kept on the tab rather than the panel so switching drawings restores the
  /// text that belonged to each drawing and closing the drawing drops it.
  final Map<String, String> _panelFilters = {};

  String panelFilter(String panel) => _panelFilters[panel] ?? '';

  void setPanelFilter(String panel, String value) {
    if (value.isEmpty) {
      _panelFilters.remove(panel);
    } else {
      _panelFilters[panel] = value;
    }
  }

  CadEngine get engine => _engine!;
  DocumentSession get session => engine.session;

  /// Retained-scene and cache state for the live frame diagnostics.
  RenderDiagnostics get renderDiagnostics => renderer.diagnostics;
  ViewportController get viewport => _viewport!;
  ToolController get tools => _tools!;

  WorkspaceSessionModel get _record => _readRecord?.call() ?? _unbound;

  /// Wires the drawing engine onto this family member.
  void attach({
    required CadEngine engine,
    SnapEngine? snapEngine,
    SelectionTool? selectionTool,
    void Function(String message)? onWrite,
  }) {
    if (_attached) return;
    _attached = true;
    _engine = engine;
    final session = engine.session;
    _unbound = WorkspaceSessionModel(id: session.id);
    _viewport = ViewportController();
    _tools = ToolController(
      session: session,
      viewportProvider: () => viewport.viewport,
      snapEngine: snapEngine,
      // The renderer rebuilds its picker when the SHX faces arrive. A
      // snapshot taken here would keep picking with the pre-font picker and
      // cache every note as TTF text, which also turned the hover outline
      // into a box.
      pickerProvider: () => renderer.picker,
      onWrite: onWrite,
      onPrompt: (message) {
        setPrompt(message);
      },
    )..defaultTool = selectionTool ?? SelectionTool();

    _changeSubscription = session.changes.listen(_onDocumentChange);
    _selectionSubscription = session.selection.changes.listen((_) {
      _bumpSelection();
    });
    viewport.addListener(_tick);
    tools.addListener(_tick);
  }

  /// Binds this host to the workspace store record for [session].
  void bindStore({
    required WorkspaceSessionModel Function() read,
    required void Function(
      WorkspaceSessionModel Function(WorkspaceSessionModel),
    )
    write,
  }) {
    _readRecord = read;
    _writeRecord = write;
  }

  /// The file this tab was opened from, if any.
  String? get filePath => engine.filePath;

  /// Import warnings, kept so the user can review them after the fact.
  List<String> get diagnostics => _record.diagnostics;

  /// A tab that shows the start screen instead of a drawing.
  ///
  /// The tab strip plus control opens one of these so New / Open can be
  /// chosen without inventing a leftover Drawing1.
  bool get isStartPage => _record.isStartPage;

  /// Set while the file for this tab is still being read.
  bool get loading => _record.loading;

  /// Why this open failed, or empty when the drawing is available.
  String get openError => _record.openError;

  /// A file tab that is not a drawing yet: still reading, or the read failed.
  ///
  /// Commands, search and the side panels stay off it until the file is in,
  /// or the user closes the tab.
  bool get isOpeningShell => loading || openError.isNotEmpty;

  CadDocument get document => session.document;
  SelectionSet get selection => session.selection;
  UndoStack get history => session.history;

  String get title => engine.title;
  bool get isDirty => engine.isDirty;

  /// Turns a start tab into an empty drawing, keeping this tab's place.
  void promoteToDrawing({String? title}) {
    if (!isStartPage) return;
    if (title != null) engine.title = title;
    _patch(
      (record) => record.copyWith(
        isStartPage: false,
        title: engine.title,
        isDirty: engine.isDirty,
      ),
    );
  }

  /// The transient prompt for the command line.
  String get prompt => state.prompt;

  /// Which layers are drawn, or null for all of them. Set by LAYISO.
  Set<String>? get isolatedLayers => _record.isolatedLayers;

  /// Whether the reference grid is drawn.
  bool get showGrid => _record.showGrid;

  void setPrompt(String message) {
    if (state.prompt == message) return;
    state = state.copyWith(prompt: message);
    _tick();
  }

  void setIsolatedLayers(Set<String>? layers) {
    _patch((record) => record.copyWith(isolatedLayers: layers));
  }

  void setShowGrid(bool value) {
    if (showGrid == value) return;
    _patch((record) => record.copyWith(showGrid: value));
  }

  void _patch(WorkspaceSessionModel Function(WorkspaceSessionModel) update) {
    final write = _writeRecord;
    if (write != null) {
      write(update);
      return;
    }
    _unbound = update(_unbound);
    _tick();
  }

  /// Records that the document has been written to [path].
  void markSaved(String path) {
    engine.markSaved(path);
    _tick();
  }

  void _onDocumentChange(DocumentChange change) {
    onGeometryInvalidated?.call(change);
    _bumpContent();
  }

  void _bumpContent() {
    state = state.copyWith(contentEpoch: state.contentEpoch + 1);
    _tick();
  }

  void _bumpSelection() {
    state = state.copyWith(selectionEpoch: state.selectionEpoch + 1);
    _tick();
  }

  /// Refreshes everything that depends on document content, for changes the
  /// document itself does not report such as a layer visibility toggle.
  ///
  /// The canvas hears [onGeometryInvalidated]. Lists hear [contentEpoch], so
  /// a layout switch still moves that counter.
  void invalidateAll() {
    onGeometryInvalidated?.call(const DocumentChange(tablesChanged: true));
    _bumpContent();
  }

  void _tick() => _ticks.tick();

  @override
  void addListener(VoidCallback listener) => _ticks.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => _ticks.removeListener(listener);

  void _teardown() {
    if (_tornDown) return;
    _tornDown = true;
    _changeSubscription?.cancel();
    _selectionSubscription?.cancel();
    _viewport?.removeListener(_tick);
    _tools?.removeListener(_tick);
    _tools?.dispose();
    renderer.dispose();
    frameTiming.dispose();
    _viewport?.dispose();
    _engine?.dispose();
    textSearch.dispose();
    _ticks.dispose();
  }
}

/// Open state and query for canvas text search on the command dock.
///
/// Kept off Riverpod so a keystroke does not rebuild the drawing, and off the
/// settings file. Each tab has its own.
class TextSearchSignal extends ChangeNotifier {
  bool open = false;
  String query = '';

  /// Opens search on the command dock. [query] replaces the field when the
  /// caller typed one.
  void request({String? query}) {
    open = true;
    if (query != null) this.query = query;
    notifyListeners();
  }

  void close() {
    if (!open) return;
    open = false;
    notifyListeners();
  }

  bool _suppressCancel = false;
  bool _clearSuppress = false;

  /// Leaves search mode for Escape.
  ///
  /// The hardware handler, the command field, and the macOS escape channel
  /// can each see this key. The channel arrives on a later turn. The first
  /// call closes search; later calls in that window still return true, so
  /// they do not cancel the command that was waiting.
  bool handleEscape() {
    if (open) {
      open = false;
      _suppressCancel = true;
      notifyListeners();
      _scheduleSuppressClear();
      return true;
    }
    return _suppressCancel;
  }

  void _scheduleSuppressClear() {
    if (_clearSuppress) return;
    _clearSuppress = true;
    // A microtask is still this key. Hold across the following event so the
    // AppKit channel, queued beside it, still counts as the same Escape.
    Future<void>(() {
      Future<void>(() {
        _clearSuppress = false;
        _suppressCancel = false;
      });
    });
  }

  /// Remembers what the field shows without notifying. The dock already rebuilt.
  void rememberQuery(String value) {
    query = value;
  }
}

/// `FIND` opens canvas text search. A following word seeds the query.
///
/// Null means the line is some other command. An empty string means open
/// without replacing the current query.
String? textSearchCommand(String text) {
  final parts = text.trim().split(RegExp(r'\s+'));
  if (parts.isEmpty || parts.first.toLowerCase() != 'find') return null;
  if (parts.length == 1) return '';
  return parts.sublist(1).join(' ');
}

class _TabTicks extends ChangeNotifier {
  void tick() => notifyListeners();
}

/// One open drawing. Prefer [DocumentTabNotifier] at new call sites.
typedef DocumentTab = DocumentTabNotifier;
