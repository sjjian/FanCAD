import 'dart:async';
import 'dart:ui' as ui;

import 'package:fancad_core/fancad_core.dart';
import 'package:meta/meta.dart';

import 'diagnostics.dart';
import 'drawing_font.dart';
import 'palette.dart';
import 'picking.dart';
import 'tessellation_cache.dart';
import 'text_cache.dart';
import 'viewport.dart';
import 'world_scene.dart';

/// What the canvas should show: content, camera and which layers, nothing
/// about how the picture gets there.
///
/// This is deliberately a terminal value rather than a stream of changes. A
/// wheel notch, a trackpad pinch, a `ZOOM` command and a resize all end up as
/// the same thing here — a camera — so the renderer never learns that a
/// "gesture" exists. Whether the camera is still moving, and how much work to
/// spend on it, is decided inside [CanvasRenderer].
@immutable
class RenderTarget {
  const RenderTarget({
    required this.document,
    required this.viewport,
    this.onlyLayers,
    this.hiddenIds = const [],
    this.plotLayers = false,
  });

  final CadDocument document;

  /// The camera the drawing should be seen through.
  final CadViewport viewport;

  /// When set, only these layers are drawn. Layer visibility on the drawing is
  /// left as it is. Used by layer isolation.
  final Set<String>? onlyLayers;

  /// Entities an isolate/hide command has taken out of the picture.
  final List<int> hiddenIds;

  /// Export preview: [onlyLayers] replaces layer visibility, and the host
  /// paints a white sheet with the grid off.
  final bool plotLayers;
}

/// Draws one canvas from one retained display list.
///
/// The picture is flattened in drawing coordinates once per document, layer or
/// level-of-detail change, then painted under whatever camera the frame asks
/// for. A pan, a zoom, a window resize and a paper-space viewport are all the
/// same operation on it, so there is no second rasteriser to switch to and no
/// path that lays text out or aligns a hairline differently.
///
/// The one piece of policy left is how much of a rebuild one frame may spend: a
/// large flatten is sliced, and the list it replaces keeps painting until the
/// new one is ready.
class CanvasRenderer {
  CanvasRenderer({TessellationCache? tessellation, ParagraphCache? paragraphs})
    : tessellation = tessellation ?? TessellationCache(),
      paragraphs = paragraphs ?? ParagraphCache();

  /// How long a zoom counts as still moving.
  ///
  /// Shared with the camera's own resize settle, so the two agree on when a
  /// gesture has stopped. Until it elapses the list keeps painting with cheap
  /// quick-text boxes and no rebuild starts.
  static const Duration settleDelay = cameraSettleDelay;

  /// Geometry shared with hit testing and the overlay, so they replay what the
  /// drawing already flattened instead of tessellating it again.
  final TessellationCache tessellation;
  final ParagraphCache paragraphs;

  DrawingFontMap _fonts = const DrawingFontMap();
  ShxFontTable _shxFonts = const ShxFontTable();

  Picker? _picker;
  WorldSceneBuilder? _worldBuilder;
  WorldScenePainter? _worldPainter;
  bool _atlasStepScheduled = false;
  WorldScene? _worldScene;
  int _worldVersion = -1;
  Set<String>? _worldLayers;
  bool _worldPlotLayers = false;
  List<int> _worldHiddenIds = const [];
  bool _worldEmpty = false;
  int _builds = 0;
  WorldSceneBuildJob? _worldJob;
  bool _worldStepScheduled = false;

  /// How much of a retained-scene build one frame may spend. The rest of the
  /// frame still paints the previous list, so a large flatten cannot freeze the
  /// camera.
  static const Duration worldStepBudget = Duration(milliseconds: 8);

  /// What a build may spend while there is nothing to paint yet.
  ///
  /// A blank canvas is worse than a long first frame, and the whole point of
  /// the smaller budget is to keep an existing picture moving.
  static const Duration worldFirstStepBudget = Duration(milliseconds: 100);

  /// A snapshot of the retained scene and cache state for diagnostics.
  RenderDiagnostics get diagnostics {
    final scene = _worldScene;
    final painter = _worldPainter;
    final blocks = _worldBuilder?.blockCache;
    final atlas = painter?.textAtlas;
    return RenderDiagnostics(
      retained: scene != null,
      builds: _builds,
      sceneBuildTime: scene?.buildTime ?? Duration.zero,
      entityCount: scene?.entityCount ?? 0,
      segmentCount: scene?.segmentCount ?? 0,
      drawnSegments: painter?.lastDrawnSegments ?? 0,
      lineDrawCalls: painter?.lastLineDrawCalls ?? 0,
      blockCacheHits: blocks?.hits ?? 0,
      blockCacheMisses: blocks?.misses ?? 0,
      blockCacheEntries: blocks?.length ?? 0,
      blockCacheWeight: blocks?.weight ?? 0,
      textAtlasPages: atlas?.pageCount ?? 0,
      textAtlasRuns: atlas?.length ?? 0,
    );
  }

  /// Called when the settle timer or a sliced build needs another frame.
  /// A notification, not a policy: the host only has to schedule a frame.
  void Function()? onNeedsPaint;

  /// The last camera handed in, used to spot a zoom or a resize.
  CadViewport? _seen;

  /// True between a zoom/resize and the settle timer firing.
  bool _moving = false;

  Timer? _settle;

  /// Palette, fonts and SHX faces the picture is built with.
  ///
  /// Bound by the canvas rather than passed to the constructor because the
  /// renderer outlives it: theme and font changes recreate the builders, but
  /// the tessellation it shares with hit testing survives.
  void bindAppearance({
    required AciPalette palette,
    DrawingFontMap? fonts,
    ShxFontTable shxFonts = const ShxFontTable(),
  }) {
    _fonts = fonts ?? const DrawingFontMap();
    _shxFonts = shxFonts;
    _worldBuilder = WorldSceneBuilder(
      palette: palette,
      cache: tessellation,
      paragraphs: paragraphs,
      fonts: _fonts,
      shxFonts: shxFonts,
    );
    _worldPainter?.onNeedsPaint = null;
    _worldPainter?.dispose();
    _worldPainter = WorldScenePainter(paragraphs: paragraphs)
      ..onNeedsPaint = _scheduleAtlasStep;
    _worldScene = null;
    _worldVersion = -1;
    _worldEmpty = false;
    _worldJob = null;
    _picker = null;
    // A flatten is only valid for the faces it was built with. Clearing here
    // keeps a caller that binds new fonts from replaying a note as TTF text.
    tessellation.clear();
    paragraphs.clear();
  }

  /// Hit testing over the same flattened geometry the canvas drew, so what is
  /// selectable is what is on screen.
  Picker get picker => _picker ??= Picker(
    cache: tessellation,
    shxFonts: _shxFonts,
    measureWidth: textMeasure,
  );

  /// Advance width for MTEXT wrapping, from the caches the drawing is built
  /// with.
  ///
  /// Snapping and picking flatten the same notes the painter draws and record
  /// them in the shared tessellation cache, so they have to measure a column
  /// the same way or the cached flatten wraps it differently from the screen.
  TextMeasure get textMeasure => textMeasureOf(paragraphs, _fonts);

  /// Draws [target]. Safe to call every frame: an unchanged document paints the
  /// list it already has, and a camera move only changes the matrix.
  void render(ui.Canvas canvas, RenderTarget target) {
    final previous = _seen;
    _track(target.viewport);
    final moving = _moving;
    // A pan tells the flatten nothing: the painter applies the camera per frame,
    // and the list covers the whole layout. Keep a rebuild off the gesture so
    // it stays smooth — but only while there is a picture to keep smooth. With
    // nothing on screen yet, waiting would just leave the canvas blank.
    final panning =
        previous != null &&
        previous.scale == target.viewport.scale &&
        previous.size == target.viewport.size &&
        previous.center != target.viewport.center;
    final holding = _worldScene != null && (moving || panning);
    if (!holding) {
      _ensureWorld(target);
      _advanceWorld(target);
    }
    final world = _worldScene;
    // A list for another layout or block is not a stand-in: painting it would
    // show the wrong space until its replacement lands. The job for the new
    // space is already running above.
    if (world == null || world.spaceName != target.document.currentBlockName) {
      return;
    }
    final painter = _worldPainter;
    if (painter == null) {
      throw StateError('CanvasRenderer.bindAppearance was never called');
    }
    painter.paint(
      canvas,
      world,
      target.viewport,
      // Small labels are boxes while the camera is moving; the settled frame
      // brings the glyphs back.
      textPixels: moving || panning
          ? WorldScenePainter.motionTextPixels
          : minimumEmittedTextPixels,
    );
  }

  /// Builds the retained list when the document, layers or level of detail has
  /// moved on.
  ///
  /// A pan or a zoom in flight paints the list it already has; that list covers
  /// the whole layout, so no camera move can expose a border it does not
  /// contain. Only a camera that outran the detail the list was flattened at
  /// (or a document change) needs a new one.
  void _ensureWorld(RenderTarget target) {
    final builder = _worldBuilder;
    if (builder == null) return;
    final job = _worldJob;
    if (job != null) {
      // A job already flattening this document at a usable detail is progress;
      // let it finish instead of throwing the work away every frame.
      final jobScale = job.reference.scale;
      final scale = target.viewport.scale;
      if (job.version == target.document.version &&
          _sameLayers(job.onlyLayers, target.onlyLayers) &&
          _sameIdSet(job.hiddenIds, target.hiddenIds) &&
          job.plotLayers == target.plotLayers &&
          scale <= jobScale * WorldSceneBuilder.previewDetail &&
          scale >= jobScale * WorldSceneBuilder.maxZoomOut) {
        return;
      }
      _worldJob = null;
    }

    final scene = _worldScene;
    final sameInputs =
        _worldVersion == target.document.version &&
        _worldPlotLayers == target.plotLayers &&
        _sameLayers(_worldLayers, target.onlyLayers) &&
        _sameIds(_worldHiddenIds, target.hiddenIds);
    // The list is flattened at four times the detail the camera asked for, so
    // it stays usable through a zoom-in. Past that, the curves it dropped to
    // point markers are what the camera would show, so it has to be rebuilt;
    // until the job lands the old one keeps painting.
    final scale = target.viewport.scale;
    final builtScale = scene?.viewport.scale ?? 0;
    final detailCurrent =
        scene != null &&
        scene.previewDetail == WorldSceneBuilder.previewDetail &&
        scale <= builtScale * WorldSceneBuilder.previewDetail &&
        scale >= builtScale * WorldSceneBuilder.maxZoomOut;
    if (sameInputs && (_worldEmpty || detailCurrent)) return;

    // Everything else — an edit, a layer toggle, a zoom that outran the detail,
    // an empty layout coming back — needs a new list. Start at once: the old
    // one keeps painting while the job is sliced across frames.
    _startWorldJob(target);
  }

  void _startWorldJob(RenderTarget target) {
    final builder = _worldBuilder;
    if (builder == null) return;
    // No camera yet: the first layout frame arrives with a usable size. Leave
    // the state untouched so the next frame tries again.
    if (!target.viewport.isUsable) return;
    _worldJob = null;
    final job = builder.begin(
      target.document,
      target.viewport,
      onlyLayers: target.onlyLayers,
      plotLayers: target.plotLayers,
      hiddenIds: target.hiddenIds.isEmpty ? null : target.hiddenIds.toSet(),
    );
    if (job == null) {
      // An empty or unusable layout has no list to flatten. Record the inputs so
      // the next settled frame does not try again, and clear the picture: the
      // background is the whole answer.
      _worldScene = null;
      _worldVersion = target.document.version;
      _worldLayers = target.onlyLayers == null ? null : {...target.onlyLayers!};
      _worldPlotLayers = target.plotLayers;
      _worldHiddenIds = [...target.hiddenIds];
      _worldEmpty = true;
      _builds++;
      return;
    }
    _worldEmpty = false;
    _worldJob = job;
  }

  /// Gives the current build a slice of this frame. The previous list keeps
  /// painting until the job finishes.
  void _advanceWorld(RenderTarget target) {
    final job = _worldJob;
    if (job == null) return;
    // The job flattens the entities it was handed when it started. An edit
    // since then makes those entities stale, so drop the job instead of
    // freezing an outdated picture and calling it current.
    if (job.version != target.document.version) {
      _worldJob = null;
      return;
    }
    final scene = job.step(
      _worldScene == null ? worldFirstStepBudget : worldStepBudget,
    );
    if (scene == null) {
      _scheduleWorldStep();
      return;
    }
    _worldScene = scene;
    _worldVersion = job.version;
    _worldLayers = job.onlyLayers == null ? null : {...job.onlyLayers!};
    _worldPlotLayers = job.plotLayers;
    _worldHiddenIds = job.hiddenIds?.toList(growable: false) ?? const [];
    _worldEmpty = false;
    _worldJob = null;
    _builds++;
  }

  void _scheduleWorldStep() {
    if (_worldStepScheduled) return;
    _worldStepScheduled = true;
    scheduleMicrotask(() {
      _worldStepScheduled = false;
      onNeedsPaint?.call();
    });
  }

  /// The text atlas renders one page per frame, so a freshly warmed sheet
  /// converges over a few frames instead of pausing in the first one.
  void _scheduleAtlasStep() {
    if (_atlasStepScheduled) return;
    _atlasStepScheduled = true;
    scheduleMicrotask(() {
      _atlasStepScheduled = false;
      onNeedsPaint?.call();
    });
  }

  /// Marks the retained list stale after a change the camera cannot explain.
  ///
  /// The list stays on screen: it is a complete picture, and the next settled
  /// frame starts its replacement. Dropping it here would either blank the
  /// canvas or need a second rasteriser to fill the gap.
  void invalidate() {
    // No longer describes the document, so the next frame rebuilds it. The
    // version is also what says an in-flight job is out of date.
    _worldVersion = -1;
    _worldJob = null;
    _worldEmpty = false;
  }

  /// Cancels a pending settle frame without dropping the list.
  ///
  /// A canvas that leaves the tree no longer needs the frame the timer would
  /// request. The next render re-arms it if the camera changed again.
  void cancelSettle() {
    _settle?.cancel();
    _settle = null;
    _moving = false;
  }

  void dispose() {
    cancelSettle();
    _worldPainter?.onNeedsPaint = null;
    _worldPainter?.dispose();
    _atlasStepScheduled = false;
    _worldJob = null;
    onNeedsPaint = null;
  }

  static bool _sameLayers(Set<String>? a, Set<String>? b) {
    if (identical(a, b)) return true;
    if (a == null || b == null) return a == b;
    if (a.length != b.length) return false;
    return a.containsAll(b);
  }

  static bool _sameIds(List<int> a, List<int> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static bool _sameIdSet(Set<int>? a, List<int> b) {
    if (a == null) return b.isEmpty;
    if (a.length != b.length) return false;
    for (final id in b) {
      if (!a.contains(id)) return false;
    }
    return true;
  }

  /// Arms the settle timer when the camera zoomed, which is the only camera
  /// change that alters what the list should store.
  ///
  /// A pan and a resize move nothing in the flatten: the painter applies the
  /// camera per frame, so they never arm the timer and never rebuild.
  void _track(CadViewport viewport) {
    final seen = _seen;
    _seen = viewport;
    if (seen == null || seen.scale == viewport.scale) return;
    _moving = true;
    _settle?.cancel();
    _settle = Timer(settleDelay, _onSettled);
  }

  void _onSettled() {
    _settle = null;
    if (!_moving) return;
    _moving = false;
    // The frame after this paints full text instead of quick-text boxes, and
    // rebuilds the list if the zoom outran the detail it was flattened at.
    onNeedsPaint?.call();
  }
}
