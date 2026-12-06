import 'package:fancad_core/fancad_core.dart';

/// Everything a built-in command may ask the application shell for.
///
/// This is a dependency a command constructor receives, not a per-call flow
/// object. A command that needs no shell capability does not take one.
abstract interface class CommandHost {
  // -------------------------------------------------------------------------
  // UI
  // -------------------------------------------------------------------------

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

  /// ARGB of the canvas the user is looking at.
  int? get canvasColor;

  // -------------------------------------------------------------------------
  // View and camera
  // -------------------------------------------------------------------------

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

  // -------------------------------------------------------------------------
  // Drawing and files
  // -------------------------------------------------------------------------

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

  // -------------------------------------------------------------------------
  // Renderer diagnostics
  // -------------------------------------------------------------------------

  /// Scene, cache, atlas and frame statistics for [session], or an empty map
  /// when that session has no canvas.
  Map<String, Object?> describeRender(DocumentSession session) => const {};

  /// Clears the rolling frame window. With [regen], also drops the retained
  /// display list so the next snapshot measures a cold build.
  void resetRenderStats(DocumentSession session, {bool regen = true}) {}

  /// A host with no UI, camera or files. Headless tests use this.
  static const CommandHost none = _NullCommandHost();
}

class _NullCommandHost implements CommandHost {
  const _NullCommandHost();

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

  @override
  Map<String, Object?> describeRender(DocumentSession session) => const {};

  @override
  void resetRenderStats(DocumentSession session, {bool regen = true}) {}
}
