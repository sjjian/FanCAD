import '../widgets/interaction/command_interaction_widget.dart';
import '../widgets/interaction/canvas_pickers.dart';
import '../widgets/interaction/interaction_tools.dart';
import 'clipboard/clipboard_interactions.dart';
import 'draw/arc_interaction.dart';
import 'draw/attdef_interaction.dart';
import 'draw/center_line_interaction.dart';
import 'draw/center_mark_interaction.dart';
import 'draw/circle_2p_interaction.dart';
import 'draw/circle_3p_interaction.dart';
import 'draw/circle_ttr_interaction.dart';
import 'draw/dim_angular_interaction.dart';
import 'draw/dim_continue_interaction.dart';
import 'draw/dim_linear_interaction.dart';
import 'draw/dim_radius_interaction.dart';
import 'draw/divide_interaction.dart';
import 'draw/donut_interaction.dart';
import 'draw/ellipse_interaction.dart';
import 'draw/hatch_interaction.dart';
import 'draw/leader_interaction.dart';
import 'draw/line_interaction.dart';
import 'draw/measure_interaction.dart';
import 'draw/mtext_interaction.dart';
import 'draw/point_interaction.dart';
import 'draw/polygon_interaction.dart';
import 'draw/polyline_interaction.dart';
import 'draw/ray_interaction.dart';
import 'draw/rectangle_interaction.dart';
import 'draw/region_interaction.dart';
import 'draw/spline_interaction.dart';
import 'draw/text_interaction.dart';
import 'draw/xline_interaction.dart';
import 'edit/align_interaction.dart';
import 'edit/array_interaction.dart';
import 'edit/attedit_interaction.dart';
import 'edit/block_interactions.dart';
import 'edit/break_interaction.dart';
import 'edit/copy_interaction.dart';
import 'edit/dim_tedit_interaction.dart';
import 'edit/fillet_interaction.dart';
import 'edit/insert_interaction.dart';
import 'edit/lengthen_interaction.dart';
import 'edit/match_prop_interaction.dart';
import 'edit/minsert_interaction.dart';
import 'edit/mirror_interaction.dart';
import 'edit/move_interaction.dart';
import 'edit/offset_interaction.dart';
import 'edit/polar_array_interaction.dart';
import 'edit/polyline_width_interaction.dart';
import 'edit/property_interactions.dart';
import 'edit/rotate_interaction.dart';
import 'edit/scale_interaction.dart';
import 'edit/selection_interaction.dart';
import 'edit/stretch_interaction.dart';
import 'edit/text_edit_interactions.dart';
import 'edit/text_object_interaction.dart';
import 'edit/trim_interaction.dart';
import 'extension/extension_interactions.dart';
import 'pro/pro_interactions.dart';
import 'pro/xref_interactions.dart';
import 'query/query_interactions.dart';
import 'view/layer_interactions.dart';
import 'view/zoom_unit_interactions.dart';

/// Builds one command's interaction widget, or null when the command has no
/// screen interaction of its own.
typedef ScreenInteractionBuilder = CommandInteractionBuilder;

final Map<String, ScreenInteractionBuilder> _interactions = {};

/// Teaches the screen's interaction widget for [commandId].
void registerScreenInteraction(
  String commandId,
  ScreenInteractionBuilder builder,
) {
  _interactions[commandId] = builder;
}

/// The widget for [commandId], or null when the generic declaration widget
/// should handle it.
ScreenInteractionBuilder? screenInteractionFor(String commandId) =>
    _interactions[commandId];

/// Installs every interaction. Idempotent, so a rebuild or a second test
/// harness is harmless.
void registerScreenInteractions() {
  registerScreenInteraction('draw.circle2p', Circle2pInteraction.new);
  registerScreenInteraction('draw.circle3p', Circle3pInteraction.new);
  registerScreenInteraction('draw.ellipse', EllipseInteraction.new);
  registerScreenInteraction(
    'draw.line',
    (session, tools) => LineInteraction(session, tools.canvasHost),
  );
  registerScreenInteraction('draw.polygon', PolygonInteraction.new);
  registerScreenInteraction('draw.arc', ArcInteraction.new);
  registerScreenInteraction('draw.polyline', PolylineInteraction.new);
  registerScreenInteraction('draw.spline', SplineInteraction.new);
  registerScreenInteraction('draw.centerMark', CenterMarkInteraction.new);
  registerScreenInteraction('draw.divide', DivideInteraction.new);
  registerScreenInteraction('draw.measure', MeasureInteraction.new);
  registerScreenInteraction('draw.hatch', HatchInteraction.new);
  registerScreenInteraction('draw.region', RegionInteraction.new);
  registerScreenInteraction('draw.centerLine', CenterLineInteraction.new);
  registerScreenInteraction('draw.circleTtr', CircleTtrInteraction.new);
  registerScreenInteraction('draw.text', TextInteraction.new);
  registerScreenInteraction('draw.mtext', MtextInteraction.new);
  registerScreenInteraction('draw.attdef', AttdefInteraction.new);
  registerScreenInteraction('draw.dimLinear', DimLinearInteraction.new);
  registerScreenInteraction('draw.dimAligned', DimAlignedInteraction.new);
  registerScreenInteraction('draw.dimRadius', DimRadiusInteraction.new);
  registerScreenInteraction('draw.dimDiameter', DimDiameterInteraction.new);
  registerScreenInteraction('draw.dimContinue', DimContinueInteraction.new);
  registerScreenInteraction('draw.dimBaseline', DimBaselineInteraction.new);
  registerScreenInteraction('draw.dimAngular', DimAngularInteraction.new);
  registerScreenInteraction('edit.move', MoveInteraction.new);
  registerScreenInteraction('edit.copy', CopyInteraction.new);
  registerScreenInteraction('edit.rotate', RotateInteraction.new);
  registerScreenInteraction('edit.scale', ScaleInteraction.new);
  registerScreenInteraction('edit.mirror', MirrorInteraction.new);
  registerScreenInteraction('edit.stretch', StretchInteraction.new);
  registerScreenInteraction('edit.align', AlignInteraction.new);
  registerScreenInteraction('edit.array', ArrayInteraction.new);
  registerScreenInteraction('edit.polarArray', PolarArrayInteraction.new);
  registerScreenInteraction('edit.offset', OffsetInteraction.new);
  registerScreenInteraction('edit.break', BreakInteraction.new);
  registerScreenInteraction('edit.lengthen', LengthenInteraction.new);
  registerScreenInteraction(
    'edit.explode',
    (s, t) => SelectionPromptInteraction(
      s,
      t,
      prompt: (l) => l.prompt_select_objects_to_explode,
    ),
  );
  registerScreenInteraction(
    'edit.join',
    (s, t) => SelectionPromptInteraction(
      s,
      t,
      prompt: (l) => l.prompt_select_join_objects,
    ),
  );
  registerScreenInteraction(
    'edit.close',
    (s, t) => SelectionPromptInteraction(
      s,
      t,
      prompt: (l) => l.prompt_select_plines_to_close,
    ),
  );
  registerScreenInteraction(
    'edit.open',
    (s, t) => SelectionPromptInteraction(
      s,
      t,
      prompt: (l) => l.prompt_select_plines_to_open,
    ),
  );
  registerScreenInteraction(
    'edit.toPolyline',
    (s, t) => SelectionPromptInteraction(
      s,
      t,
      prompt: (l) => l.prompt_select_lines_to_convert,
    ),
  );
  registerScreenInteraction(
    'edit.reverse',
    (s, t) => SelectionPromptInteraction(
      s,
      t,
      prompt: (l) => l.prompt_select_lines_or_plines,
    ),
  );
  registerScreenInteraction('edit.overkill', NoPromptInteraction.new);
  registerScreenInteraction(
    'edit.union',
    (s, t) => SelectionPromptInteraction(
      s,
      t,
      prompt: (l) => l.prompt_select_objects,
    ),
  );
  registerScreenInteraction(
    'edit.subtract',
    (s, t) => SelectionPromptInteraction(
      s,
      t,
      prompt: (l) => l.prompt_select_objects,
    ),
  );
  registerScreenInteraction(
    'edit.intersect',
    (s, t) => SelectionPromptInteraction(
      s,
      t,
      prompt: (l) => l.prompt_select_objects,
    ),
  );
  registerScreenInteraction('edit.matchProp', MatchPropInteraction.new);
  registerScreenInteraction('edit.changeColor', ChangeColorInteraction.new);
  registerScreenInteraction('edit.changeLayer', ChangeLayerInteraction.new);
  registerScreenInteraction(
    'edit.changeLinetype',
    ChangeLinetypeInteraction.new,
  );
  registerScreenInteraction(
    'edit.changeLineweight',
    ChangeLineweightInteraction.new,
  );
  registerScreenInteraction('edit.dimensionText', DimensionTextInteraction.new);
  registerScreenInteraction('edit.justifyText', JustifyTextInteraction.new);
  registerScreenInteraction('edit.textContent', TextContentInteraction.new);
  registerScreenInteraction('edit.dimTedit', DimTeditInteraction.new);
  registerScreenInteraction('edit.polylineWidth', PolylineWidthInteraction.new);
  registerScreenInteraction(
    'edit.hatch',
    (s, t) => SelectionPromptInteraction(
      s,
      t,
      prompt: (l) => l.prompt_select_hatch_objects,
    ),
  );
  registerScreenInteraction(
    'edit.attdef',
    (s, t) => SelectionPromptInteraction(
      s,
      t,
      prompt: (l) => l.prompt_select_text_objects,
    ),
  );
  registerScreenInteraction('edit.trim', TrimInteraction.new);
  registerScreenInteraction('edit.extend', ExtendInteraction.new);
  registerScreenInteraction('edit.fillet', FilletInteraction.new);
  registerScreenInteraction('edit.chamfer', ChamferInteraction.new);
  registerScreenInteraction('edit.block', BlockInteraction.new);
  registerScreenInteraction('block.new', NoPromptInteraction.new);
  registerScreenInteraction('block.edit', BlockNameInteraction.new);
  registerScreenInteraction('block.close', NoPromptInteraction.new);
  registerScreenInteraction('block.update', BlockNameInteraction.new);
  registerScreenInteraction('block.delete', BlockNameInteraction.new);
  registerScreenInteraction('edit.insert', InsertInteraction.new);
  registerScreenInteraction('edit.minsert', MinsertInteraction.new);
  registerScreenInteraction('edit.attedit', AtteditInteraction.new);
  registerScreenInteraction('edit.textObject', TextObjectInteraction.new);
  registerScreenInteraction('query.angle', AngleInteraction.new);
  registerScreenInteraction('query.distance', DistanceInteraction.new);
  registerScreenInteraction('query.id', IdPointInteraction.new);
  registerScreenInteraction(
    'query.area',
    (s, t) => SelectionPromptInteraction(
      s,
      t,
      prompt: (l) => l.prompt_select_closed_objects,
    ),
  );
  registerScreenInteraction(
    'query.list',
    (s, t) => SelectionPromptInteraction(
      s,
      t,
      prompt: (l) => l.prompt_select_objects,
    ),
  );
  registerScreenInteraction(
    'view.isolateObjects',
    (s, t) => SelectionPromptInteraction(
      s,
      t,
      prompt: (l) => l.prompt_select_objects_keep_visible,
    ),
  );
  registerScreenInteraction(
    'view.hideObjects',
    (s, t) => SelectionPromptInteraction(
      s,
      t,
      prompt: (l) => l.prompt_select_objects_to_hide,
    ),
  );
  registerScreenInteraction('view.zoomWindow', ZoomWindowInteraction.new);
  registerScreenInteraction('view.units', UnitsInteraction.new);
  registerScreenInteraction(
    'layer.setCurrent',
    (s, t) => LayerNameInteraction(s, t, (l) => l.prompt_enter_layer_name),
  );
  registerScreenInteraction(
    'layer.isolate',
    (s, t) =>
        LayerNameInteraction(s, t, (l) => l.prompt_enter_layer_to_isolate),
  );
  registerScreenInteraction(
    'layer.delete',
    (s, t) => LayerNameInteraction(s, t, (l) => l.prompt_enter_layer_to_delete),
  );
  registerScreenInteraction(
    'layer.toggleVisible',
    (s, t) => LayerNameInteraction(s, t, (l) => l.prompt_enter_layer_name),
  );
  registerScreenInteraction(
    'layer.toggleLock',
    (s, t) => LayerNameInteraction(s, t, (l) => l.prompt_enter_layer_name),
  );
  registerScreenInteraction('xref.attach', AttachInteraction.new);
  registerScreenInteraction('layout.mview', MviewInteraction.new);
  registerScreenInteraction('layout.copy', LayoutCopyInteraction.new);
  registerScreenInteraction('layout.delete', LayoutDeleteInteraction.new);
  registerScreenInteraction('layout.order', LayoutOrderInteraction.new);
  registerScreenInteraction('layout.vplayer', VplayerInteraction.new);
  registerScreenInteraction('layout.vpscale', VpscaleInteraction.new);
  registerScreenInteraction('layout.vplock', ViewportIndexInteraction.new);
  registerScreenInteraction('layout.vpmax', ViewportIndexInteraction.new);
  registerScreenInteraction('layout.vpmin', ViewportIndexInteraction.new);
  registerScreenInteraction('layout.vpon', ViewportIndexInteraction.new);
  registerScreenInteraction('xref.bind', XrefNameInteraction.new);
  registerScreenInteraction('xref.detach', XrefNameInteraction.new);
  registerScreenInteraction('xref.reload', XrefNameInteraction.new);
  registerScreenInteraction(
    'edit.copyClip',
    (s, t) => SelectionPromptInteraction(
      s,
      t,
      prompt: (l) => l.prompt_select_objects,
    ),
  );
  registerScreenInteraction(
    'edit.cutClip',
    (s, t) => SelectionPromptInteraction(
      s,
      t,
      prompt: (l) => l.prompt_select_objects,
    ),
  );
  registerScreenInteraction('edit.copyBase', CopyBaseInteraction.new);
  registerScreenInteraction('edit.pasteClip', PasteInteraction.new);
  registerScreenInteraction('edit.pasteBlock', PasteInteraction.new);
  registerScreenInteraction('edit.pasteOrig', NoPromptInteraction.new);
  registerScreenInteraction('extensions.doc', NoPromptInteraction.new);
  registerScreenInteraction('extensions.list', NoPromptInteraction.new);
  registerScreenInteraction('extensions.read', ExtensionNameInteraction.new);
  registerScreenInteraction('extensions.write', ExtensionNameInteraction.new);
  registerScreenInteraction('extensions.delete', ExtensionNameInteraction.new);
  registerScreenInteraction('extensions.run', NoPromptInteraction.new);
  registerScreenInteraction('draw.leader', LeaderInteraction.new);
  registerScreenInteraction('draw.donut', DonutInteraction.new);
  registerScreenInteraction('draw.point', PointInteraction.new);
  registerScreenInteraction('draw.rectangle', RectangleInteraction.new);
  registerScreenInteraction('draw.xline', XlineInteraction.new);
  registerScreenInteraction('draw.ray', RayInteraction.new);
}
