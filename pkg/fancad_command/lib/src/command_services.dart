import 'package:fancad_core/fancad_core.dart';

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
  @override
  void notify(String message, {bool isError = false});

  /// Fits the view to [bounds], or to the drawing extents when null.
  @override
  void zoomTo(Bounds2? bounds);

  /// Multiplies the zoom about the centre of the view.
  @override
  void zoomBy(double factor);

  /// Centres the view on a point without changing the zoom.
  @override
  void panTo(Vec2 center);

  /// Remembers the current camera the first time it is called.
  ///
  /// Block editing saves the layout view here and restores it on close.
  /// A later call keeps that first camera.
  @override
  void holdView() {}

  /// Restores the camera saved by [holdView] and forgets it.
  ///
  /// Returns false when nothing was saved, so the caller can fit the drawing.
  @override
  bool restoreHeldView() => false;

  /// Forgets a held camera without moving the view.
  @override
  void dropHeldView() {}

  /// Requests a repaint, for commands that change render state only.
  @override
  void invalidate();

  /// Reveals a panel by id, for example `layers` or `properties`.
  @override
  void revealPanel(String panelId);

  /// Camera of the active view, or an empty map when the host has none.
  ///
  /// Used by `query.viewport` so the assistant can reuse the visible window
  /// as a `query.entities` filter. Headless tests leave this empty.
  @override
  Map<String, Object?> describeView() => const {};

  /// Live session statistics for `query.session`.
  ///
  /// Selection count, camera, snap and any command already running. Empty
  /// when the host has no session to describe; the command then reports only
  /// what [DocumentSession] itself knows.
  @override
  Map<String, Object?> describeSession(DocumentSession session) => const {};

  /// Display title of the drawing behind [session].
  @override
  String drawingTitle(DocumentSession session) => session.id;

  /// File the drawing behind [session] was opened from or saved to.
  @override
  String? drawingPath(DocumentSession session) => null;

  /// Whether the drawing behind [session] has unsaved changes.
  @override
  bool drawingIsDirty(DocumentSession session) => false;

  /// Paper layout left by VPMAX, or null when the sheet is not maximized.
  @override
  String? maximizedLayout(DocumentSession session) => null;

  /// Viewport index left by VPMAX, or null when the sheet is not maximized.
  @override
  int? maximizedViewport(DocumentSession session) => null;

  /// Records or clears the maximized viewport for [session].
  ///
  /// This is view state, so the host owns it rather than the drawing session.
  @override
  void setMaximizedViewport(
    DocumentSession session, {
    String? layout,
    int? index,
  }) {}

  /// Parsed SHX faces for emit, plot and transform ghosts. Empty until the
  /// host loads fonts from disk; headless tests keep the TTF fallback.
  @override
  ShxFontTable shxFontsFor(DocumentSession session) => const ShxFontTable();

  @override
  Future<ShxFontTable> loadShxFontsFor(DocumentSession session) async =>
      shxFontsFor(session);

  /// Opens and saves drawings. The host supplies the instance it injected,
  /// so commands do not construct a second file service.
  @override
  DrawingFileService get drawingFiles => DrawingFileService();

  /// Asks the user to approve a set of pending changes. Returns true when the
  /// caller may proceed. Non-interactive hosts return their default policy.
  @override
  Future<bool> requestApproval(String title, String details);

  /// UI language (`en` / `zh`). Interactive prompts look up copy from this.
  /// Headless tests keep English.
  @override
  String get locale => 'en';

  /// ARGB of the canvas the user is looking at.
  ///
  /// Screenshots for the assistant use this so a line keeps the colour on
  /// screen. Null means the host has no theme, and the picture stays on
  /// white paper. File plots ignore it.
  @override
  int? get canvasColor => null;

  /// Opens the export pane on the active drawing.
  ///
  /// Omitted [format] and [scope] keep that drawing's last choice.
  /// A headless host ignores the call.
  @override
  void openExport({String? format, String? scope}) {}

  /// Opens the attribute editor for one insert after it was placed.
  ///
  /// INSERT uses this to put the reference on the drawing with its defaults
  /// first, then ask for values, matching the insert button on the blocks
  /// panel. Headless hosts ignore the call.
  @override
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
