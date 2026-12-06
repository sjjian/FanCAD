// ignore_for_file: invalid_annotation_target

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:fancad_core/fancad_core.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

import 'input.dart';

part 'command.g.dart';

/// How risky a command is, which decides whether an AI turn may run it
/// unattended.
enum CommandRisk {
  /// Reads only. Safe to run without asking.
  readOnly,

  /// Creates or edits geometry. Undoable, so it runs then reports.
  edit,

  /// Deletes data, writes files, or touches settings. Requires confirmation
  /// when the caller is not the user.
  destructive,
}

/// Whether a command is offered to the language model as a tool.
enum AiExposure {
  /// Advertised as a callable tool.
  tool,

  /// Callable, but only after explicit user approval.
  approvalRequired,

  /// Hidden from the model, for example UI-only commands like `zoom.in`.
  ///
  /// Still listed for MCP, so a caller can run `file.open`.
  hidden,

  /// Available in the app, and left out of AI chat and MCP.
  ///
  /// Only `extensions.run`, which evaluates unsaved source, is here. Chat runs
  /// unsaved code through its own `exec` tool. Writing, deleting and running
  /// a saved extension are [approvalRequired] instead.
  hostOnly,
}

/// The outcome of running a command.
@immutable
@JsonSerializable(
  createFactory: false,
  includeIfNull: false,
  ignoreUnannotated: true,
)
class CommandResult {
  const CommandResult({
    required this.status,
    this.message = '',
    this.data,
    this.transaction,
  });

  const CommandResult.ok({this.message = '', this.data})
    : status = CommandStatus.ok,
      transaction = null;

  const CommandResult.cancelled([this.message = 'Cancelled'])
    : status = CommandStatus.cancelled,
      data = null,
      transaction = null;

  const CommandResult.failed(this.message)
    : status = CommandStatus.failed,
      data = null,
      transaction = null;

  @JsonKey(toJson: _statusName)
  final CommandStatus status;
  @JsonKey(toJson: _omitEmptyString)
  final String message;

  /// Structured payload. Returned verbatim to plugins and, for AI tool calls,
  /// serialized as the tool result.
  ///
  /// A map rather than a free-form object, because this value has to survive
  /// JSON serialisation on its way to a plugin or a model, and a named field is
  /// the difference between a result the caller can read and one it has to
  /// guess at.
  @JsonKey()
  final Map<String, Object?>? data;

  /// The transaction this command produced, when it changed the drawing.
  @JsonKey(name: 'change', includeIfNull: false, toJson: _transactionChange)
  final CommittedTransaction? transaction;

  bool get isOk => status == CommandStatus.ok;
  bool get isCancelled => status == CommandStatus.cancelled;
  bool get isFailed => status == CommandStatus.failed;

  CommandResult withTransaction(CommittedTransaction? value) => CommandResult(
    status: status,
    message: message,
    data: data,
    transaction: value,
  );

  Map<String, Object?> toJson() => _$CommandResultToJson(this);

  @override
  String toString() => 'CommandResult(${status.name}: $message)';
}

enum CommandStatus { ok, cancelled, failed }

/// Supplies command input.
///
/// A command written once against this interface works in all three entry
/// points: interactively at the crosshair, non-interactively from a script or
/// plugin, and as an AI tool call. The implementation decides where a value
/// comes from; the command never knows the difference.
abstract class CommandInput {
  /// Whether prompts can actually reach a user. AI and script callers report
  /// false, which lets a command choose a sensible non-interactive path
  /// instead of hanging.
  bool get isInteractive;

  /// True when a missing prompt may be redirected to the crosshair.
  ///
  /// Scripted and plugin callers stay false so an unanswered vertex is an
  /// error. An AI host that can hand a prompt to the person reports true
  /// without becoming [isInteractive] until the person actually takes over.
  bool get canHandOff => false;

  /// Set when the run was cancelled; long loops should poll it.
  bool get isCancelled;

  /// Resolves one typed input requirement.
  ///
  /// This is the single primitive behind [CommandInputPrompts]. A scripted
  /// host answers from arguments, an interactive host opens an input session,
  /// and a fallback host hands the prompt to the person when needed.
  Future<T?> ask<T>(InputSpec<T> spec);

  /// The last point the user picked, including a selection click.
  ///
  /// Commands such as TTR use this as the side hint; scripted callers leave it
  /// null and fall back to the entity itself.
  Vec2? get lastPick;

  /// Writes a line to the command history pane.
  void write(String message);

  /// Updates the transient status line without adding history.
  void status(String message);

  /// Installs live feedback for the prompts that follow.
  ///
  /// The builder is called with the resolved cursor position on every pointer
  /// move, which is what lets a command show the rectangle it is about to draw
  /// while still being written as a straight-line script. Non-interactive hosts
  /// ignore it, so a command needs no branch for the AI or scripting case.
  void setPreview(PreviewBuilder? builder) {}

  /// Extra points to mark, typically the vertices collected so far.
  void setMarkers(List<Vec2> points) {}
}

/// Convenience prompts built on [CommandInput.ask].
///
/// A host only has to answer [CommandInput.ask] and expose the session state;
/// these helpers keep the interactive, scripted and fallback hosts from growing
/// three copies of the same parameter rules. The spec owns the presentation,
/// default and validation rules, so adding an input type does not touch a host.
extension CommandInputPrompts on CommandInput {
  Future<Vec2> point(String message, {Vec2? basePoint, String? name}) async {
    final value = await ask(
      PointInputSpec.prompt(message, name: name, basePoint: basePoint),
    );
    if (value == null) throw const CommandCancelled();
    return value;
  }

  Future<Vec2?> pointOrNull(String message, {Vec2? basePoint, String? name}) =>
      ask(
        PointInputSpec.prompt(
          message,
          name: name,
          basePoint: basePoint,
          emptyPolicy: InputEmptyPolicy.finish,
        ),
      );

  Future<PointOrKeyword?> pointOrKeyword(
    String message, {
    Vec2? basePoint,
    List<String> keywords = const [],
    String? name,
  }) => ask(
    PointOrKeywordInputSpec.prompt(
      message,
      name: name,
      basePoint: basePoint,
      keywords: keywords,
    ),
  );

  Future<double> distance(
    String message, {
    Vec2? basePoint,
    String? name,
  }) async {
    final value = await ask(
      DistanceInputSpec.prompt(message, name: name, basePoint: basePoint),
    );
    if (value == null) throw const CommandCancelled();
    return value;
  }

  Future<double> angle(String message, {Vec2? basePoint, String? name}) async {
    final value = await ask(
      AngleInputSpec.prompt(message, name: name, basePoint: basePoint),
    );
    if (value == null) throw const CommandCancelled();
    return value;
  }

  Future<double> number(
    String message, {
    double? defaultValue,
    String? name,
  }) async {
    final value = await ask(
      NumberInputSpec.prompt(message, name: name, defaultValue: defaultValue),
    );
    if (value == null) throw const CommandCancelled();
    return value;
  }

  Future<int> integer(String message, {int? defaultValue, String? name}) async {
    final value = await ask(
      IntegerInputSpec.prompt(message, name: name, defaultValue: defaultValue),
    );
    if (value == null) throw const CommandCancelled();
    return value;
  }

  Future<String> text(
    String message, {
    String? defaultValue,
    InputNameMode nameMode = InputNameMode.free,
    InputCandidates? candidates,
    InputValidator<String>? validator,
    String? name,
  }) async {
    final value = await ask(
      TextInputSpec.prompt(
        message,
        name: name,
        defaultValue: defaultValue,
        nameMode: nameMode,
        candidates: candidates,
        validator: validator,
      ),
    );
    if (value == null) throw const CommandCancelled();
    return value;
  }

  Future<String> keyword(
    String message,
    List<String> options, {
    String? defaultOption,
    String? name,
  }) async {
    final value = await ask(
      KeywordInputSpec.prompt(
        message,
        options,
        name: name,
        defaultOption: defaultOption,
      ),
    );
    if (value == null) throw const CommandCancelled();
    return value;
  }

  Future<bool> confirm(
    String message, {
    bool defaultValue = false,
    String? name,
  }) async {
    final value = await ask(
      ConfirmInputSpec.prompt(message, name: name, defaultValue: defaultValue),
    );
    return value ?? defaultValue;
  }

  Future<int> entity(
    String message, {
    SelectionFilter? filter,
    String? name,
  }) async {
    final value = await ask(
      EntityInputSpec.prompt(message, name: name, filter: filter),
    );
    if (value == null) throw const CommandCancelled();
    return value;
  }

  Future<List<int>> selection(
    String message, {
    bool useExistingSelection = true,
    bool single = false,
    String? name,
  }) async {
    final value = await ask(
      SelectionInputSpec.prompt(
        message,
        name: name,
        useExistingSelection: useExistingSelection,
        single: single,
      ),
    );
    if (value == null) throw const CommandCancelled();
    return value;
  }

  Future<Bounds2> window(String message, {String? name}) async {
    final value = await ask(WindowInputSpec.prompt(message, name: name));
    if (value == null) throw const CommandCancelled();
    return value;
  }
}

/// UI-facing host services.
///
/// A command that only notifies or asks for approval depends on this narrow
/// interface, not the whole host.
abstract interface class CommandUiPort {
  void notify(String message, {bool isError = false});

  /// Reveals a panel by id, for example `layers` or `properties`.
  void revealPanel(String panelId);

  /// Opens the export pane on the active drawing.
  void openExport({String? format, String? scope});

  /// Opens the attribute editor for one insert after it was placed.
  void requestAttributeEdit(int entityId);

  /// Asks the user to approve a set of pending changes.
  Future<bool> requestApproval(String title, String details);

  /// UI language (`en` / `zh`).
  String get locale;
}

/// View and camera host services.
abstract interface class CommandViewPort {
  /// Fits the view to [bounds], or to the drawing extents when null.
  void zoomTo(Bounds2? bounds);

  /// Multiplies the zoom about the centre of the view.
  void zoomBy(double factor);

  /// Centres the view on a point without changing the zoom.
  void panTo(Vec2 center);

  /// Remembers the current camera the first time it is called.
  void holdView();

  /// Restores the camera saved by [holdView] and forgets it.
  bool restoreHeldView();

  /// Forgets a held camera without moving the view.
  void dropHeldView();

  /// Requests a repaint, for commands that change render state only.
  void invalidate();

  /// Camera of the active view, or an empty map when the host has none.
  Map<String, Object?> describeView();

  /// ARGB of the canvas the user is looking at.
  int? get canvasColor;
}

/// Drawing metadata and file host services.
abstract interface class CommandDrawingPort {
  /// Opens and saves drawings.
  DrawingFileService get drawingFiles;

  /// Live session statistics for `query.session`.
  Map<String, Object?> describeSession(DocumentSession session);

  /// Display title of the drawing behind [session].
  String drawingTitle(DocumentSession session);

  /// File the drawing behind [session] was opened from or saved to.
  String? drawingPath(DocumentSession session);

  /// Whether the drawing behind [session] has unsaved changes.
  bool drawingIsDirty(DocumentSession session);

  /// Paper layout left by VPMAX, or null when the sheet is not maximized.
  String? maximizedLayout(DocumentSession session);

  /// Viewport index left by VPMAX, or null when the sheet is not maximized.
  int? maximizedViewport(DocumentSession session);

  /// Records or clears the maximized viewport for [session].
  void setMaximizedViewport(
    DocumentSession session, {
    String? layout,
    int? index,
  });

  /// Parsed SHX faces for emit, plot and transform ghosts.
  ShxFontTable shxFontsFor(DocumentSession session);

  Future<ShxFontTable> loadShxFontsFor(DocumentSession session);
}

/// Composite host services: the convenience implementation a desktop host
/// usually provides.
///
/// Commands do not depend on this whole interface. [CommandContext] projects
/// it into [CommandUiPort], [CommandViewPort] and [CommandDrawingPort], so a
/// command only sees what it calls and a headless host can pass narrower
/// port objects instead.
abstract class CommandServices
    implements CommandUiPort, CommandViewPort, CommandDrawingPort {
  void notify(String message, {bool isError = false});

  /// Fits the view to [bounds], or to the drawing extents when null.
  void zoomTo(Bounds2? bounds);

  /// Multiplies the zoom about the centre of the view.
  void zoomBy(double factor);

  /// Centres the view on a point without changing the zoom.
  void panTo(Vec2 center);

  /// Remembers the current camera the first time it is called.
  ///
  /// Block editing saves the layout view here and restores it on close.
  /// A later call keeps that first camera.
  void holdView() {}

  /// Restores the camera saved by [holdView] and forgets it.
  ///
  /// Returns false when nothing was saved, so the caller can fit the drawing.
  bool restoreHeldView() => false;

  /// Forgets a held camera without moving the view.
  void dropHeldView() {}

  /// Requests a repaint, for commands that change render state only.
  void invalidate();

  /// Reveals a panel by id, for example `layers` or `properties`.
  void revealPanel(String panelId);

  /// Camera of the active view, or an empty map when the host has none.
  ///
  /// Used by `query.viewport` so the assistant can reuse the visible window
  /// as a `query.entities` filter. Headless tests leave this empty.
  Map<String, Object?> describeView() => const {};

  /// Live session statistics for `query.session`.
  ///
  /// Selection count, camera, snap and any command already running. Empty
  /// when the host has no session to describe; the command then reports only
  /// what [DocumentSession] itself knows.
  Map<String, Object?> describeSession(DocumentSession session) => const {};

  /// Display title of the drawing behind [session].
  String drawingTitle(DocumentSession session) => session.id;

  /// File the drawing behind [session] was opened from or saved to.
  String? drawingPath(DocumentSession session) => null;

  /// Whether the drawing behind [session] has unsaved changes.
  bool drawingIsDirty(DocumentSession session) => false;

  /// Paper layout left by VPMAX, or null when the sheet is not maximized.
  String? maximizedLayout(DocumentSession session) => null;

  /// Viewport index left by VPMAX, or null when the sheet is not maximized.
  int? maximizedViewport(DocumentSession session) => null;

  /// Records or clears the maximized viewport for [session].
  ///
  /// This is view state, so the host owns it rather than the drawing session.
  void setMaximizedViewport(
    DocumentSession session, {
    String? layout,
    int? index,
  }) {}

  /// Parsed SHX faces for emit, plot and transform ghosts. Empty until the
  /// host loads fonts from disk; headless tests keep the TTF fallback.
  ShxFontTable shxFontsFor(DocumentSession session) => const ShxFontTable();

  Future<ShxFontTable> loadShxFontsFor(DocumentSession session) async =>
      shxFontsFor(session);

  /// Opens and saves drawings. The host supplies the instance it injected,
  /// so commands do not construct a second file service.
  DrawingFileService get drawingFiles => DrawingFileService();

  /// Asks the user to approve a set of pending changes. Returns true when the
  /// caller may proceed. Non-interactive hosts return their default policy.
  Future<bool> requestApproval(String title, String details);

  /// UI language (`en` / `zh`). Interactive prompts look up copy from this.
  /// Headless tests keep English.
  String get locale => 'en';

  /// ARGB of the canvas the user is looking at.
  ///
  /// Screenshots for the assistant use this so a line keeps the colour on
  /// screen. Null means the host has no theme, and the picture stays on
  /// white paper. File plots ignore it.
  int? get canvasColor => null;

  /// Opens the export pane on the active drawing.
  ///
  /// Omitted [format] and [scope] keep that drawing's last choice.
  /// A headless host ignores the call.
  void openExport({String? format, String? scope}) {}

  /// Opens the attribute editor for one insert after it was placed.
  ///
  /// INSERT uses this to put the reference on the drawing with its defaults
  /// first, then ask for values, matching the insert button on the blocks
  /// panel. Headless hosts ignore the call.
  void requestAttributeEdit(int entityId) {}

  static const CommandServices none = _NullServices();
}

/// Live render and frame statistics for the host's canvas.
///
/// Deliberately separate from [CommandServices]: these numbers describe the
/// renderer, not the drawing. Business commands such as `query.session` must
/// not grow a dependency on them, and a headless host can simply not implement
/// this interface.
abstract interface class RenderStatsSource {
  /// Scene, cache, atlas and frame statistics for [session], or an empty map
  /// when that session has no canvas.
  Map<String, Object?> describeRender(DocumentSession session);

  /// Clears the rolling frame window. With [regen], also drops the retained
  /// display list so the next snapshot measures a cold build.
  void resetRenderStats(DocumentSession session, {bool regen = true});
}

class _NullServices implements CommandServices {
  const _NullServices();

  @override
  void requestAttributeEdit(int entityId) {}

  @override
  void notify(String message, {bool isError = false}) {}

  @override
  void zoomTo(Bounds2? bounds) {}

  @override
  void zoomBy(double factor) {}

  @override
  void panTo(Vec2 center) {}

  @override
  void holdView() {}

  @override
  bool restoreHeldView() => false;

  @override
  void dropHeldView() {}

  @override
  void invalidate() {}

  @override
  void revealPanel(String panelId) {}

  @override
  Map<String, Object?> describeView() => const {};

  @override
  Map<String, Object?> describeSession(DocumentSession session) => const {};

  @override
  String drawingTitle(DocumentSession session) => session.id;

  @override
  String? drawingPath(DocumentSession session) => null;

  @override
  bool drawingIsDirty(DocumentSession session) => false;

  @override
  String? maximizedLayout(DocumentSession session) => null;

  @override
  int? maximizedViewport(DocumentSession session) => null;

  @override
  void setMaximizedViewport(
    DocumentSession session, {
    String? layout,
    int? index,
  }) {}

  @override
  ShxFontTable shxFontsFor(DocumentSession session) => const ShxFontTable();

  @override
  Future<ShxFontTable> loadShxFontsFor(DocumentSession session) async =>
      shxFontsFor(session);

  @override
  DrawingFileService get drawingFiles => const DrawingFileService();

  @override
  String get locale => 'en';

  @override
  int? get canvasColor => null;

  @override
  void openExport({String? format, String? scope}) {}

  @override
  Future<bool> requestApproval(String title, String details) async => false;
}

/// Everything a command handler receives.
class CommandContext {
  CommandContext({
    required this.session,
    required this.args,
    required this.input,
    CommandServices? services,
    CommandUiPort? ui,
    CommandViewPort? view,
    CommandDrawingPort? drawing,
    RenderStatsSource? renderStats,
    this.source = ChangeSource.user,
    this.commandId = '',
  }) : ui = ui ?? services ?? CommandServices.none,
       view = view ?? services ?? CommandServices.none,
       drawing = drawing ?? services ?? CommandServices.none,
       renderStats =
           renderStats ??
           (services is RenderStatsSource
               ? services as RenderStatsSource
               : null);

  final DocumentSession session;
  final CommandArgs args;
  final CommandInput input;
  final ChangeSource source;
  final String commandId;

  /// UI-facing host services for this run.
  final CommandUiPort ui;

  /// View and camera host services for this run.
  final CommandViewPort view;

  /// Drawing metadata and file host services for this run.
  final CommandDrawingPort drawing;

  /// Renderer diagnostics, when the host implements them.
  final RenderStatsSource? renderStats;

  /// Ids the transaction layer refused because their layer is locked.
  ///
  /// The registry turns this into one command result note, so a partial edit
  /// cannot report success for objects that never moved.
  final Set<int> skippedByLock = {};

  CadDocument get document => session.document;
  SelectionSet get selection => session.selection;

  /// Runs [body] in a transaction attributed to this command's source.
  CommittedTransaction? edit(
    String label,
    void Function(Transaction transaction) body,
  ) => session.edit(
    label,
    body,
    source: source,
    onTransaction: (transaction) => skippedByLock.addAll(transaction.skipped),
  );

  /// Resolves a point parameter: an explicit argument wins, otherwise the user
  /// is prompted. This ordering is what lets the same command be scripted.
  Future<Vec2> resolvePoint(
    String name,
    String prompt, {
    Vec2? basePoint,
  }) async {
    final provided = args.point(name);
    if (provided != null) {
      args.consume(name);
      return provided;
    }
    return input.point(prompt, basePoint: basePoint, name: name);
  }

  Future<double> resolveNumber(
    String name,
    String prompt, {
    double? defaultValue,
  }) async {
    final provided = args.number(name);
    if (provided != null) {
      args.consume(name);
      return provided;
    }
    return input.number(prompt, defaultValue: defaultValue, name: name);
  }

  Future<String> resolveText(
    String name,
    String prompt, {
    String? defaultValue,
    InputNameMode nameMode = InputNameMode.free,
    InputCandidates? candidates,
    InputValidator<String>? validator,
  }) async {
    final provided = args.text(name);
    if (provided != null && provided.isNotEmpty) {
      args.consume(name);
      return provided;
    }
    return input.text(
      prompt,
      defaultValue: defaultValue,
      nameMode: nameMode,
      candidates: candidates,
      validator: validator,
      name: name,
    );
  }

  /// Resolves an entity set: explicit ids, then (interactively) the current
  /// selection, then a pick prompt. Headless callers must pass ids — a leftover
  /// pick is not a silent target.
  Future<List<int>> resolveSelection(
    String name,
    String prompt, {
    bool single = false,
  }) async {
    final provided = args.ids(name);
    if (provided != null && provided.isNotEmpty) {
      args.consume(name);
      return provided;
    }
    // An interactive run always shows the step, with the current selection as
    // its starting value. Skipping it would hide the count and make Enter feel
    // inconsistent with every other command.
    return input.selection(
      prompt,
      useExistingSelection: input.isInteractive,
      single: single,
      name: name,
    );
  }

  /// Resolves one entity id: an explicit argument, then a single pick.
  Future<int> resolveEntity(
    String name,
    String prompt, {
    SelectionFilter? filter,
  }) async {
    final provided = args.integer(name);
    if (provided != null) {
      args.consume(name);
      return provided;
    }
    return input.entity(prompt, filter: filter, name: name);
  }
}

/// The handler signature.
typedef CommandHandler =
    FutureOr<CommandResult> Function(CommandContext context);

String _statusName(CommandStatus status) => status.name;

String? _omitEmptyString(String value) => value.isEmpty ? null : value;

Map<String, Object?>? _transactionChange(CommittedTransaction? transaction) {
  if (transaction == null) return null;
  return {
    'label': transaction.label,
    'summary': transaction.summarize(),
    'added': transaction.change.added,
    'removed': transaction.change.removed,
    'modified': transaction.change.modified,
  };
}

/// A registered command.
///
/// This single declaration is simultaneously a command palette entry, a
/// command-line verb, a keybinding target, a plugin API surface and an AI tool.
@immutable
@JsonSerializable(
  createFactory: false,
  includeIfNull: false,
  ignoreUnannotated: true,
)
class CommandDescriptor {
  const CommandDescriptor({
    required this.id,
    required this.title,
    required this.handler,
    this.category = 'General',
    this.description = '',
    this.params = const [],
    this.aliases = const [],
    this.risk = CommandRisk.edit,
    this.riskOf,
    this.aiExposure = AiExposure.tool,
    this.icon,
    this.keybindings = const [],
    this.when,
    this.extensionId = '',
    this.repeatable = true,
  });

  /// Dotted, namespaced identifier, for example `draw.line`.
  @JsonKey()
  final String id;

  /// Human-readable name for the palette.
  @JsonKey()
  final String title;

  @JsonKey(includeToJson: false)
  final CommandHandler handler;
  @JsonKey()
  final String category;

  /// Longer explanation. Doubles as the tool description sent to the model, so
  /// it should read as instructions rather than as UI copy.
  @JsonKey(toJson: _omitEmptyString)
  final String description;

  @JsonKey(toJson: _paramsToJson)
  final List<CommandParam> params;

  /// Command-line abbreviations, mirroring AutoCAD's aliases such as `L` for
  /// line or `CO` for copy.
  @JsonKey(toJson: _omitEmptyStringList)
  final List<String> aliases;

  /// The risk advertised in help and lists, before any arguments are known.
  @JsonKey(toJson: _riskName)
  final CommandRisk risk;

  /// Risk for one call, when arguments can raise it above [risk].
  @JsonKey(includeToJson: false)
  final CommandRisk Function(Map<String, Object?> args)? riskOf;

  /// What a call with [args] can do. Approval and the script gate use this,
  /// so `edit.apply` with `replace: true` counts as destructive.
  CommandRisk riskFor(Map<String, Object?> args) => riskOf?.call(args) ?? risk;
  @JsonKey(includeToJson: false)
  final AiExposure aiExposure;

  /// Icon identifier resolved by the UI layer.
  @JsonKey(includeToJson: false)
  final String? icon;

  /// Chord strings such as `ctrl+shift+p`. The first is shown in the palette;
  /// extras are additional activators (numpad keys, Home).
  @JsonKey(includeToJson: false)
  final List<String> keybindings;

  /// The chord shown in the UI, or null when the command has no keybinding.
  String? get defaultKeybinding =>
      keybindings.isEmpty ? null : keybindings.first;

  /// Context expression that gates availability, for example
  /// `hasSelection && !readOnly`.
  @JsonKey(includeToJson: false)
  final String? when;

  /// The plugin that contributed this command; empty for built-ins.
  @JsonKey(toJson: _omitEmptyString)
  final String extensionId;

  /// Whether pressing Enter on an empty command line repeats it.
  @JsonKey(includeToJson: false)
  final bool repeatable;

  bool get isBuiltIn => extensionId.isEmpty;

  /// The tool name advertised to the model. Dots are not accepted by some
  /// providers, so they are normalized to underscores.
  String get toolName => id.replaceAll('.', '_').replaceAll('-', '_');

  /// The JSON Schema for this command's parameters.
  ///
  /// Ad-hoc prompts are never part of a descriptor, so every entry here has a
  /// name; the null check keeps a misdeclared spec out of the schema instead of
  /// emitting a `null` property.
  Map<String, Object?> toolSchema() => InputSpec.schemaFor(params);

  /// The full tool definition handed to the LLM provider.
  Map<String, Object?> toToolDefinition() => {
    'name': toolName,
    'description': description.isEmpty ? title : description,
    'parameters': toolSchema(),
  };

  Map<String, Object?> toJson() => _$CommandDescriptorToJson(this);

  @override
  String toString() => 'CommandDescriptor($id)';
}

List<Map<String, Object?>> _paramsToJson(List<CommandParam> params) =>
    InputSpec.rowsFor(params);

List<String>? _omitEmptyStringList(List<String> values) =>
    values.isEmpty ? null : values;

String _riskName(CommandRisk risk) => risk.name;

/// A resolved argument map with typed accessors.
///
/// Values arrive from three places (interactive prompts, the command line, a
/// JSON tool call), so a single lenient decoder keeps command implementations
/// free of parsing noise.
class CommandArgs {
  CommandArgs(Map<String, Object?> values)
    : _values = Map<String, Object?>.from(values);

  CommandArgs.empty() : _values = {};

  final Map<String, Object?> _values;
  final Set<String> _consumed = {};

  /// Whether a command already answered [name].
  ///
  /// The context and input share one [CommandArgs], so a value resolved through
  /// either side is not offered again to the next prompt.
  bool isConsumed(String name) => _consumed.contains(name);

  void consume(String name) => _consumed.add(name);

  Map<String, Object?> get raw => Map.unmodifiable(_values);
  bool get isEmpty => _values.isEmpty;
  bool get isNotEmpty => _values.isNotEmpty;

  bool has(String name) => _values[name] != null;

  void set(String name, Object? value) => _values[name] = value;

  Object? operator [](String name) => _values[name];

  String? text(String name) {
    final value = _values[name];
    if (value == null) return null;
    return value is String ? value : value.toString();
  }

  double? number(String name) {
    final value = _values[name];
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.trim());
    return null;
  }

  int? integer(String name) {
    final value = _values[name];
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  bool? boolean(String name) {
    final value = _values[name];
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final normalized = value.trim().toLowerCase();
      if (const {'y', 'yes', 'true', '1', 'on'}.contains(normalized)) {
        return true;
      }
      if (const {'n', 'no', 'false', '0', 'off'}.contains(normalized)) {
        return false;
      }
    }
    return null;
  }

  /// Accepts `[x, y]`, `{'x': .., 'y': ..}` or a `"x,y"` string.
  Vec2? point(String name) {
    final value = _values[name];
    return parsePoint(value);
  }

  /// Leftover-safe vertex list: array, JSON string, wrapped map, or flat pairs.
  List<Vec2> points(String name) {
    final value = _values[name] ?? _values['vertices'];
    return parsePoints(value);
  }

  /// Accepts a list of ids, a single id, or a comma separated string.
  List<int>? ids(String name) {
    final value = _values[name];
    if (value == null) return null;
    if (value is int) return [value];
    if (value is List) {
      return [
        for (final item in value)
          if (item is num)
            item.toInt()
          else if (item is String && int.tryParse(item) != null)
            int.parse(item),
      ];
    }
    if (value is String) {
      final parts = value.split(RegExp(r'[,\s]+')).where((p) => p.isNotEmpty);
      final parsed = [for (final part in parts) ?int.tryParse(part)];
      return parsed.isEmpty ? null : parsed;
    }
    return null;
  }

  Map<String, Object?>? object(String name) {
    final value = _values[name];
    return value is Map<String, Object?> ? value : null;
  }

  static Vec2? parsePoint(Object? value) {
    if (value == null) return null;
    if (value is Vec2) return value;
    if (value is List && value.length >= 2) {
      final x = value[0];
      final y = value[1];
      if (x is num && y is num) return Vec2(x.toDouble(), y.toDouble());
      if (x is String && y is String) {
        final px = double.tryParse(x);
        final py = double.tryParse(y);
        if (px != null && py != null) return Vec2(px, py);
      }
    }
    if (value is Map) {
      final x = value['x'];
      final y = value['y'];
      if (x is num && y is num) return Vec2(x.toDouble(), y.toDouble());
    }
    if (value is String) {
      final parts = value.split(',');
      if (parts.length >= 2) {
        final x = double.tryParse(parts[0].trim());
        final y = double.tryParse(parts[1].trim());
        if (x != null && y != null) return Vec2(x, y);
      }
    }
    return null;
  }

  /// Leftover vertex payloads must not collapse to an empty list silently.
  ///
  /// Models often send a JSON string, a `{points: ...}` wrapper, a map keyed
  /// by index, or a flat `[x1, y1, x2, y2]` list. Those still have to become
  /// vertices. An unreadable leftover stays empty so the command can fail
  /// with a shape the model can correct.
  static List<Vec2> parsePoints(Object? value) {
    if (value == null) return const [];
    if (value is String) {
      final trimmed = value.trim();
      if (trimmed.isEmpty) return const [];
      try {
        return parsePoints(jsonDecode(trimmed));
      } catch (_) {
        final pairs = [
          for (final part in trimmed.split(RegExp(r'[;\s]+')))
            if (part.contains(',')) ?parsePoint(part),
        ];
        return pairs;
      }
    }
    if (value is Map) {
      final nested = value['points'] ?? value['vertices'];
      if (nested != null && !identical(nested, value)) {
        return parsePoints(nested);
      }
      final keys = value.keys.map((key) => '$key').toList()..sort();
      return [for (final key in keys) ?parsePoint(value[key])];
    }
    if (value is! List) return const [];
    final asPoints = [for (final item in value) ?parsePoint(item)];
    if (asPoints.length >= 2) return asPoints;
    if (value.length >= 4) {
      final flat = <Vec2>[];
      for (var i = 0; i + 1 < value.length; i += 2) {
        final point = parsePoint([value[i], value[i + 1]]);
        if (point != null) flat.add(point);
      }
      if (flat.length >= 2) return flat;
    }
    return asPoints;
  }

  @override
  String toString() => 'CommandArgs($_values)';
}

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
