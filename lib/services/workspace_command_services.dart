import 'dart:math' as math;

import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';

import '../commands/command_host.dart';

import 'workspace.dart';

/// The workspace projected into the host commands see.
///
/// A command must not reach into the workspace: it asks for a camera move, a
/// drawing title or a render snapshot. This adapter is that boundary. It owns
/// the read-only and camera behaviour, and forwards the few capabilities the
/// workspace already exposes as UI signals.
class WorkspaceCommandHost implements CommandHost {
  WorkspaceCommandHost(this._workspace);

  final WorkspaceNotifier _workspace;

  // -------------------------------------------------------------------------
  // UI and workspace-owned capabilities
  // -------------------------------------------------------------------------

  @override
  void notify(String message, {bool isError = false}) =>
      _workspace.notify(message, isError: isError);

  @override
  void revealPanel(String panelId) => _workspace.revealPanel(panelId);

  @override
  void openExport({String? format, String? scope}) =>
      _workspace.openExport(format: format, scope: scope);

  @override
  void requestAttributeEdit(int entityId) =>
      _workspace.requestAttributeEdit(entityId);

  @override
  Future<bool> requestApproval(String title, String details) =>
      _workspace.requestApprovalFor(title, details, const []);

  @override
  String get locale => _workspace.locale;

  @override
  int? get canvasColor => _workspace.canvasColor;

  @override
  DrawingFileService get drawingFiles => _workspace.drawingFiles;

  @override
  ShxFontTable shxFontsFor(DocumentSession session) =>
      _workspace.shxFontsFor(session);

  @override
  Future<ShxFontTable> loadShxFontsFor(DocumentSession session) =>
      _workspace.loadShxFontsFor(session);

  // -------------------------------------------------------------------------
  // Camera
  // -------------------------------------------------------------------------

  @override
  void zoomTo(Bounds2? bounds) {
    final tab = _workspace.active;
    if (tab == null) return;
    final occlusion = _workspace.viewOcclusion;
    if (bounds == null) {
      tab.viewport.zoomToExtents(
        tab.document,
        insetLeft: occlusion.left,
        insetRight: occlusion.right,
      );
      return;
    }
    tab.viewport.zoomTo(
      bounds,
      insetLeft: occlusion.left,
      insetRight: occlusion.right,
    );
  }

  @override
  void zoomBy(double factor) =>
      _workspace.active?.viewport.zoomAtCenter(factor);

  @override
  void panTo(Vec2 center) => _workspace.active?.viewport.centerOn(center);

  @override
  void holdView() => _workspace.active?.viewport.holdView();

  @override
  bool restoreHeldView() =>
      _workspace.active?.viewport.restoreHeldView() ?? false;

  @override
  void dropHeldView() => _workspace.active?.viewport.dropHeldView();

  @override
  void invalidate() => _workspace.active?.invalidateAll();

  @override
  Map<String, Object?> describeView() {
    final tab = _workspace.active;
    if (tab == null) return const {};
    return _describedView(tab.viewport.viewport);
  }

  /// Camera centre and scale of the full canvas, with [visible] and [size]
  /// cropped to the interval the side panes do not cover.
  Map<String, Object?> _describedView(CadViewport view) {
    final occlusion = _workspace.viewOcclusion;
    final box = view.visibleThrough(
      left: occlusion.left,
      right: occlusion.right,
    );
    final width = math.max(
      0.0,
      view.size.width - occlusion.left - occlusion.right,
    );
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

  // -------------------------------------------------------------------------
  // Drawing metadata
  // -------------------------------------------------------------------------

  @override
  String drawingTitle(DocumentSession session) {
    final tab = _workspace.tabForSession(session);
    return tab?.title ?? session.id;
  }

  @override
  String? drawingPath(DocumentSession session) =>
      _workspace.tabForSession(session)?.filePath;

  @override
  bool drawingIsDirty(DocumentSession session) =>
      _workspace.tabForSession(session)?.isDirty ?? session.isDirty;

  @override
  String? maximizedLayout(DocumentSession session) =>
      _workspace.tabForSession(session)?.maximizedLayoutName;

  @override
  int? maximizedViewport(DocumentSession session) =>
      _workspace.tabForSession(session)?.maximizedViewportIndex;

  @override
  void setMaximizedViewport(
    DocumentSession session, {
    String? layout,
    int? index,
  }) {
    final tab = _workspace.tabForSession(session);
    if (tab == null) return;
    tab.maximizedLayoutName = layout;
    tab.maximizedViewportIndex = index;
  }

  // -------------------------------------------------------------------------
  // Diagnostics
  // -------------------------------------------------------------------------

  /// Statistics for [session], without bringing its tab forward.
  ///
  /// Counts and the camera only. Picked geometry stays on `query.selection`,
  /// and entity totals stay on `query.summary`.
  @override
  Map<String, Object?> describeSession(DocumentSession session) {
    final tab = _workspace.tabForSession(session);
    Map<String, Object?>? viewport;
    if (tab != null) {
      viewport = _describedView(tab.viewport.viewport);
    }
    final model = _workspace.model;
    final engines = _workspace.snapEngine;
    final path = tab?.filePath?.trim() ?? '';
    final running = _workspace.commandRuns.runningFor(session.id)?.trim() ?? '';
    final current = _workspace.commandRuns.sessionIfAny(session.id)?.current;
    final prompt = (current?.prompt?.trim().isNotEmpty ?? false)
        ? current!.prompt!.trim()
        : current?.description.trim() ?? '';
    final collected = model.activeSessionId == session.id
        ? model.collectedPointCount
        : 0;
    final modes = [for (final mode in engines.modes) mode.name]..sort();
    return {
      'drawingId': session.id,
      'title': tab?.title ?? session.id,
      if (path.isNotEmpty) 'path': path,
      'selectionCount': session.selection.ids.length,
      'viewport': viewport,
      'snapEnabled': engines.enabled,
      'snapModes': modes,
      'ortho': engines.tracking.ortho,
      'polar': engines.tracking.polar,
      'grid': tab?.showGrid ?? true,
      if (running.isNotEmpty) 'runningCommand': running,
      if (prompt.isNotEmpty) 'prompt': prompt,
      if (collected > 0) 'collectedPointCount': collected,
      'lastCreatedIds': [...model.lastCreatedIds.take(32)],
      'lastModifiedIds': [...model.lastModifiedIds.take(32)],
    };
  }

  @override
  Map<String, Object?> describeRender(DocumentSession session) {
    final tab = _workspace.tabForSession(session);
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
    final tab = _workspace.tabForSession(session);
    if (tab == null) return;
    tab.frameTiming.clear();
    if (regen) tab.invalidateAll();
  }
}
