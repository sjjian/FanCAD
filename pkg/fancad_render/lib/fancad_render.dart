/// The FanCAD viewport and its interaction layer.
///
/// The drawing is flattened once into a `WorldScene`: culled with the spatial
/// index, tessellated at a tolerance matched to the zoom, and merged into one
/// batch per colour and line weight. The list stays in drawing coordinates, so
/// a pan or a zoom only changes the transform the painter applies. PNG and
/// SVG/PDF output paint the same list, which keeps screen and plot in step.
///
/// On top of that sits the interaction layer: a snap engine that turns a cursor
/// position into the point the user meant, and a tool state machine that every
/// interactive command is written against.
///
/// Pipeline types used only by tests live in `package:fancad_render/testing.dart`.
library;

export 'src/cad_canvas.dart';
export 'src/canvas_renderer.dart';
export 'src/diagnostics.dart';
export 'src/drawing_font.dart' show DrawingFontMap;
export 'src/dynamic_input.dart';
export 'src/overlay.dart' show OverlayModel, OverlayTheme;
export 'src/palette.dart';
export 'src/picking.dart' show GripHit, LayoutSpace, PickHit, Picker;
export 'src/plot_image.dart'
    show plotImageLongEdge, plotPixelSize, renderPlotPng;
export 'src/plotter.dart';
export 'src/select_tool.dart';
export 'src/snap.dart';
export 'src/tessellation_cache.dart' show TessellationCache;
export 'src/tool.dart';
export 'src/viewport.dart';
export 'src/viewport_controller.dart';
