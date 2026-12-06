import 'dart:io';

import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_render/fancad_render.dart';
import 'package:flutter/widgets.dart';

import 'app_localizations.dart';
import 'locale.dart';
export 'app_localizations.dart';
export 'locale.dart';

/// Looks up [AppLocalizations] the way OpenHare does, with English as the
/// leftover when no delegate is in the tree (headless tests, a forgotten wrap).
extension FanCadL10nContext on BuildContext {
  AppLocalizations get l10n =>
      AppLocalizations.of(this) ?? lookupAppLocalizations(const Locale('en'));
}

AppLocalizations l10nForLanguage(String locale) =>
    lookupAppLocalizations(Locale(FanCadLanguage.parse(locale)));

extension FanCadL10nLookups on AppLocalizations {
  String commandTitle(String id, String fallback) {
    return switch (id) {
      'file.new' => command_file_new,
      'file.open' => command_file_open,
      'file.save' => command_file_save,
      'file.saveAs' => command_file_save_as,
      'file.close' => command_file_close,
      'file.openRecent' => command_file_open_recent,
      'file.audit' => command_file_audit,
      'draw.line' => command_draw_line,
      'draw.polyline' => command_draw_polyline,
      'draw.spline' => command_draw_spline,
      'draw.rectangle' => command_draw_rectangle,
      'draw.circle' => command_draw_circle,
      'draw.circle2p' => command_draw_circle_2p,
      'draw.circle3p' => command_draw_circle_3p,
      'draw.circleTtr' => command_draw_circle_ttr,
      'draw.donut' => command_draw_donut,
      'draw.arc' => command_draw_arc,
      'draw.polygon' => command_draw_polygon,
      'draw.ellipse' => command_draw_ellipse,
      'draw.xline' => command_draw_xline,
      'draw.ray' => command_draw_ray,
      'draw.point' => command_draw_point,
      'draw.divide' => command_draw_divide,
      'draw.measure' => command_draw_measure,
      'draw.text' => command_draw_text,
      'draw.mtext' => command_draw_mtext,
      'draw.leader' => command_draw_leader,
      'draw.hatch' => command_draw_hatch,
      'draw.region' => command_draw_region,
      'draw.dimLinear' => command_draw_dim_linear,
      'draw.dimAligned' => command_draw_dim_aligned,
      'draw.dimRadius' => command_draw_dim_radius,
      'draw.dimDiameter' => command_draw_dim_diameter,
      'draw.centerMark' => command_draw_center_mark,
      'draw.centerLine' => command_draw_center_line,
      'draw.dimAngular' => command_draw_dim_angular,
      'draw.dimContinue' => command_draw_dim_continue,
      'draw.dimBaseline' => command_draw_dim_baseline,
      'annot.dimstyle' => command_annot_dimstyle,
      'annot.textstyle' => command_annot_textstyle,
      'edit.erase' => command_edit_erase,
      'edit.apply' => command_edit_apply,
      'edit.overkill' => command_edit_overkill,
      'edit.union' => command_edit_union,
      'edit.subtract' => command_edit_subtract,
      'edit.intersect' => command_edit_intersect,
      'edit.move' => command_edit_move,
      'edit.copy' => command_edit_copy,
      'edit.copyClip' => command_edit_copy_clip,
      'edit.copyBase' => command_edit_copy_base,
      'edit.cutClip' => command_edit_cut_clip,
      'edit.pasteClip' => command_edit_paste_clip,
      'edit.pasteOrig' => command_edit_paste_orig,
      'edit.pasteBlock' => command_edit_paste_block,
      'edit.stretch' => command_edit_stretch,
      'edit.rotate' => command_edit_rotate,
      'edit.scale' => command_edit_scale,
      'edit.mirror' => command_edit_mirror,
      'edit.align' => command_edit_align,
      'edit.array' => command_edit_array,
      'edit.polarArray' => command_edit_polar_array,
      'edit.offset' => command_edit_offset,
      'edit.trim' => command_edit_trim,
      'edit.extend' => command_edit_extend,
      'edit.fillet' => command_edit_fillet,
      'edit.chamfer' => command_edit_chamfer,
      'edit.break' => command_edit_break,
      'edit.lengthen' => command_edit_lengthen,
      'edit.explode' => command_edit_explode,
      'edit.block' => command_edit_block,
      'edit.insert' => command_edit_insert,
      'edit.minsert' => command_edit_minsert,
      'block.update' => command_block_update,
      'block.delete' => command_block_delete,
      'block.new' => command_block_new,
      'block.edit' => command_block_edit,
      'block.close' => command_block_close,
      'edit.join' => command_edit_join,
      'edit.close' => command_edit_close,
      'edit.open' => command_edit_open,
      'edit.polylineWidth' => command_edit_polyline_width,
      'edit.hatch' => command_edit_hatch,
      'edit.toPolyline' => command_edit_to_polyline,
      'edit.reverse' => command_edit_reverse,
      'edit.undo' => command_edit_undo,
      'edit.redo' => command_edit_redo,
      'edit.changeLayer' => command_edit_change_layer,
      'edit.changeColor' => command_edit_change_color,
      'edit.changeLinetype' => command_edit_change_linetype,
      'edit.changeLineweight' => command_edit_change_lineweight,
      'edit.dimensionText' => command_edit_dimension_text,
      'edit.dimTedit' => command_edit_dim_tedit,
      'edit.textContent' => command_edit_text_content,
      'edit.textObject' => command_edit_text_object,
      'edit.justifyText' => command_edit_justify_text,
      'edit.matchProp' => command_edit_match_prop,
      'view.zoomExtents' => command_view_zoom_extents,
      'view.zoomWindow' => command_view_zoom_window,
      'view.zoomIn' => command_view_zoom_in,
      'view.zoomOut' => command_view_zoom_out,
      'view.zoomSelected' => command_view_zoom_selected,
      'view.regen' => command_view_regen,
      'workbench.preferences' => command_workbench_preferences,
      'select.all' => command_select_all,
      'select.none' => command_select_none,
      'select.query' => command_select_query,
      'view.isolateObjects' => command_view_isolate_objects,
      'view.hideObjects' => command_view_hide_objects,
      'view.unisolateObjects' => command_view_unisolate_objects,
      'layer.new' => command_layer_new,
      'layer.update' => command_layer_update,
      'layer.setCurrent' => command_layer_set_current,
      'layer.toggleVisible' => command_layer_toggle_visible,
      'layer.isolate' => command_layer_isolate,
      'layer.showAll' => command_layer_show_all,
      'layer.toggleLock' => command_layer_toggle_lock,
      'layer.delete' => command_layer_delete,
      'query.summary' => command_query_summary,
      'query.fonts' => command_query_fonts,
      'query.list' => command_query_list,
      'query.entities' => command_query_entities,
      'query.selection' => command_query_selection,
      'query.session' => command_query_session,
      'query.viewport' => command_query_viewport,
      'query.id' => command_query_id,
      'query.distance' => command_query_distance,
      'query.angle' => command_query_angle,
      'query.formSelection' => command_query_form_selection,
      'query.area' => command_query_area,
      'query.layers' => command_query_layers,
      'layout.list' => command_layout_list,
      'layout.new' => command_layout_new,
      'layout.update' => command_layout_update,
      'layout.delete' => command_layout_delete,
      'layout.copy' => command_layout_copy,
      'layout.order' => command_layout_order,
      'layout.mview' => command_layout_mview,
      'layout.vpscale' => command_layout_vpscale,
      'layout.vplock' => command_layout_vplock,
      'layout.vpon' => command_layout_vpon,
      'layout.vplayer' => command_layout_vplayer,
      'layout.vpmax' => command_layout_vpmax,
      'layout.vpmin' => command_layout_vpmin,
      'print.export' => command_print_export,
      'xref.attach' => command_xref_attach,
      'xref.reload' => command_xref_reload,
      'xref.detach' => command_xref_detach,
      'xref.bind' => command_xref_bind,
      'extensions.doc' => command_extensions_doc,
      'extensions.list' => command_extensions_list,
      'extensions.read' => command_extensions_read,
      'extensions.write' => command_extensions_write,
      'extensions.delete' => command_extensions_delete,
      'extensions.run' => command_extensions_run,
      'file.list' => command_file_list,
      'file.activate' => command_file_activate,
      'draw.attdef' => command_draw_attdef,
      'edit.attedit' => command_edit_attedit,
      'edit.attdef' => command_edit_attdef,
      'view.units' => command_view_units,
      _ => fallback,
    };
  }

  /// Palette / HUD blurb. Unknown leftover ids keep the registry English.
  String commandDescription(String id, String fallback) {
    return switch (id) {
      'file.new' => command_file_new_desc,
      'file.open' => command_file_open_desc,
      'file.save' => command_file_save_desc,
      'file.saveAs' => command_file_save_as_desc,
      'file.close' => command_file_close_desc,
      'file.openRecent' => command_file_open_recent_desc,
      'file.audit' => command_file_audit_desc,
      'file.list' => command_file_list_desc,
      'file.activate' => command_file_activate_desc,
      'draw.line' => command_draw_line_desc,
      'draw.polyline' => command_draw_polyline_desc,
      'draw.spline' => command_draw_spline_desc,
      'draw.rectangle' => command_draw_rectangle_desc,
      'draw.circle' => command_draw_circle_desc,
      'draw.circle2p' => command_draw_circle_2p_desc,
      'draw.circle3p' => command_draw_circle_3p_desc,
      'draw.circleTtr' => command_draw_circle_ttr_desc,
      'draw.donut' => command_draw_donut_desc,
      'draw.arc' => command_draw_arc_desc,
      'draw.polygon' => command_draw_polygon_desc,
      'draw.ellipse' => command_draw_ellipse_desc,
      'draw.xline' => command_draw_xline_desc,
      'draw.ray' => command_draw_ray_desc,
      'draw.point' => command_draw_point_desc,
      'draw.divide' => command_draw_divide_desc,
      'draw.measure' => command_draw_measure_desc,
      'draw.text' => command_draw_text_desc,
      'draw.mtext' => command_draw_mtext_desc,
      'draw.attdef' => command_draw_attdef_desc,
      'draw.leader' => command_draw_leader_desc,
      'draw.hatch' => command_draw_hatch_desc,
      'draw.region' => command_draw_region_desc,
      'draw.dimLinear' => command_draw_dim_linear_desc,
      'draw.dimAligned' => command_draw_dim_aligned_desc,
      'draw.dimRadius' => command_draw_dim_radius_desc,
      'draw.dimDiameter' => command_draw_dim_diameter_desc,
      'draw.centerMark' => command_draw_center_mark_desc,
      'draw.centerLine' => command_draw_center_line_desc,
      'draw.dimAngular' => command_draw_dim_angular_desc,
      'draw.dimContinue' => command_draw_dim_continue_desc,
      'draw.dimBaseline' => command_draw_dim_baseline_desc,
      'annot.dimstyle' => command_annot_dimstyle_desc,
      'annot.textstyle' => command_annot_textstyle_desc,
      'edit.erase' => command_edit_erase_desc,
      'edit.apply' => command_edit_apply_desc,
      'edit.overkill' => command_edit_overkill_desc,
      'edit.union' => command_edit_union_desc,
      'edit.subtract' => command_edit_subtract_desc,
      'edit.intersect' => command_edit_intersect_desc,
      'edit.move' => command_edit_move_desc,
      'edit.copy' => command_edit_copy_desc,
      'edit.copyClip' => command_edit_copy_clip_desc,
      'edit.copyBase' => command_edit_copy_base_desc,
      'edit.cutClip' => command_edit_cut_clip_desc,
      'edit.pasteClip' => command_edit_paste_clip_desc,
      'edit.pasteOrig' => command_edit_paste_orig_desc,
      'edit.pasteBlock' => command_edit_paste_block_desc,
      'edit.stretch' => command_edit_stretch_desc,
      'edit.rotate' => command_edit_rotate_desc,
      'edit.scale' => command_edit_scale_desc,
      'edit.mirror' => command_edit_mirror_desc,
      'edit.align' => command_edit_align_desc,
      'edit.array' => command_edit_array_desc,
      'edit.polarArray' => command_edit_polar_array_desc,
      'edit.offset' => command_edit_offset_desc,
      'edit.trim' => command_edit_trim_desc,
      'edit.extend' => command_edit_extend_desc,
      'edit.fillet' => command_edit_fillet_desc,
      'edit.chamfer' => command_edit_chamfer_desc,
      'edit.break' => command_edit_break_desc,
      'edit.lengthen' => command_edit_lengthen_desc,
      'edit.explode' => command_edit_explode_desc,
      'edit.block' => command_edit_block_desc,
      'edit.insert' => command_edit_insert_desc,
      'edit.minsert' => command_edit_minsert_desc,
      'block.update' => command_block_update_desc,
      'block.delete' => command_block_delete_desc,
      'block.new' => command_block_new_desc,
      'block.edit' => command_block_edit_desc,
      'block.close' => command_block_close_desc,
      'edit.join' => command_edit_join_desc,
      'edit.close' => command_edit_close_desc,
      'edit.open' => command_edit_open_desc,
      'edit.polylineWidth' => command_edit_polyline_width_desc,
      'edit.hatch' => command_edit_hatch_desc,
      'edit.toPolyline' => command_edit_to_polyline_desc,
      'edit.reverse' => command_edit_reverse_desc,
      'edit.undo' => command_edit_undo_desc,
      'edit.redo' => command_edit_redo_desc,
      'edit.changeLayer' => command_edit_change_layer_desc,
      'edit.changeColor' => command_edit_change_color_desc,
      'edit.changeLinetype' => command_edit_change_linetype_desc,
      'edit.changeLineweight' => command_edit_change_lineweight_desc,
      'edit.dimensionText' => command_edit_dimension_text_desc,
      'edit.dimTedit' => command_edit_dim_tedit_desc,
      'edit.textContent' => command_edit_text_content_desc,
      'edit.textObject' => command_edit_text_object_desc,
      'edit.justifyText' => command_edit_justify_text_desc,
      'edit.matchProp' => command_edit_match_prop_desc,
      'edit.attedit' => command_edit_attedit_desc,
      'edit.attdef' => command_edit_attdef_desc,
      'view.zoomExtents' => command_view_zoom_extents_desc,
      'view.zoomWindow' => command_view_zoom_window_desc,
      'view.zoomIn' => command_view_zoom_in_desc,
      'view.zoomOut' => command_view_zoom_out_desc,
      'view.zoomSelected' => command_view_zoom_selected_desc,
      'view.regen' => command_view_regen_desc,
      'view.units' => command_view_units_desc,
      'workbench.preferences' => command_workbench_preferences_desc,
      'select.all' => command_select_all_desc,
      'select.none' => command_select_none_desc,
      'select.query' => command_select_query_desc,
      'view.isolateObjects' => command_view_isolate_objects_desc,
      'view.hideObjects' => command_view_hide_objects_desc,
      'view.unisolateObjects' => command_view_unisolate_objects_desc,
      'layer.new' => command_layer_new_desc,
      'layer.update' => command_layer_update_desc,
      'layer.setCurrent' => command_layer_set_current_desc,
      'layer.toggleVisible' => command_layer_toggle_visible_desc,
      'layer.isolate' => command_layer_isolate_desc,
      'layer.showAll' => command_layer_show_all_desc,
      'layer.toggleLock' => command_layer_toggle_lock_desc,
      'layer.delete' => command_layer_delete_desc,
      'query.summary' => command_query_summary_desc,
      'query.fonts' => command_query_fonts_desc,
      'query.list' => command_query_list_desc,
      'query.entities' => command_query_entities_desc,
      'query.selection' => command_query_selection_desc,
      'query.session' => command_query_session_desc,
      'query.viewport' => command_query_viewport_desc,
      'query.id' => command_query_id_desc,
      'query.distance' => command_query_distance_desc,
      'query.angle' => command_query_angle_desc,
      'query.formSelection' => command_query_form_selection_desc,
      'query.area' => command_query_area_desc,
      'query.layers' => command_query_layers_desc,
      'layout.list' => command_layout_list_desc,
      'layout.new' => command_layout_new_desc,
      'layout.update' => command_layout_update_desc,
      'layout.delete' => command_layout_delete_desc,
      'layout.copy' => command_layout_copy_desc,
      'layout.order' => command_layout_order_desc,
      'layout.mview' => command_layout_mview_desc,
      'layout.vpscale' => command_layout_vpscale_desc,
      'layout.vplock' => command_layout_vplock_desc,
      'layout.vpon' => command_layout_vpon_desc,
      'layout.vplayer' => command_layout_vplayer_desc,
      'layout.vpmax' => command_layout_vpmax_desc,
      'layout.vpmin' => command_layout_vpmin_desc,
      'print.export' => command_print_export_desc,
      'xref.attach' => command_xref_attach_desc,
      'xref.reload' => command_xref_reload_desc,
      'xref.detach' => command_xref_detach_desc,
      'xref.bind' => command_xref_bind_desc,
      'extensions.doc' => command_extensions_doc_desc,
      'extensions.list' => command_extensions_list_desc,
      'extensions.read' => command_extensions_read_desc,
      'extensions.write' => command_extensions_write_desc,
      'extensions.delete' => command_extensions_delete_desc,
      'extensions.run' => command_extensions_run_desc,
      _ => fallback,
    };
  }

  /// Leftover unknown categories keep the registry English name.
  String commandCategory(String name) {
    return switch (name) {
      'File' => category_file,
      'Draw' => category_draw,
      'Modify' => category_modify,
      'View' => category_view,
      'Select' => category_select,
      'Layers' => category_layers,
      'Inquiry' => category_inquiry,
      'Output' => category_output,
      'Extensions' => category_extensions,
      _ => name,
    };
  }

  String snapModeLabel(SnapMode mode) {
    return switch (mode) {
      SnapMode.endpoint => snap_endpoint,
      SnapMode.midpoint => snap_midpoint,
      SnapMode.center => snap_center,
      SnapMode.quadrant => snap_quadrant,
      SnapMode.intersection => snap_intersection,
      SnapMode.perpendicular => snap_perpendicular,
      SnapMode.tangent => snap_tangent,
      SnapMode.node => snap_node,
      SnapMode.nearest => snap_nearest,
    };
  }

  String revealInFolder() {
    if (Platform.isMacOS) return show_in_finder;
    if (Platform.isWindows) return show_in_explorer;
    return show_in_folder;
  }

  String commandCount(int count) =>
      count == 1 ? commands_count_one : commands_count_many(count);

  String recentFileCount(int count) =>
      count == 1 ? recent_file_count_one : recent_file_count_many(count);

  String importWarningTitle(int count) =>
      count == 1 ? import_warning_title_one : import_warning_title_many(count);
}

/// Registry search plus leftover Chinese titles the English index cannot see.
///
/// The command list keeps its registry score order, but every field is
/// normalized the same way as a panel filter: trim, lower case, split on
/// whitespace and require each token. A single-token query still takes the
/// registry's fuzzy score so a typo can find a command; multi-token queries
/// must match every word.
List<CommandDefinition> searchCommandsLocalized(
  CommandRegistry registry,
  String query,
  AppLocalizations l10n, {
  int limit = 60,
}) {
  final fromRegistry = _searchRegistry(registry, query, limit);
  final tokens = [
    for (final token in query.trim().toLowerCase().split(RegExp(r'\s+')))
      if (token.isNotEmpty) token,
  ];
  if (tokens.isEmpty) return fromRegistry;
  bool matches(CommandDefinition descriptor) {
    final fields = [
      descriptor.id.toLowerCase(),
      descriptor.title.toLowerCase(),
      descriptor.description.toLowerCase(),
      l10n.commandTitle(descriptor.id, descriptor.title).toLowerCase(),
      l10n
          .commandDescription(descriptor.id, descriptor.description)
          .toLowerCase(),
      l10n.commandCategory(descriptor.category).toLowerCase(),
      descriptor.aliases.join(' ').toLowerCase(),
    ];
    return tokens.every(
      (token) => fields.any((field) => field.contains(token)),
    );
  }

  // One token keeps the registry's fuzzy scoring. Multiple tokens are an AND
  // search, so a partial/fuzzy hit cannot survive on one word alone.
  final scored = tokens.length == 1
      ? fromRegistry
      : [
          for (final descriptor in fromRegistry)
            if (matches(descriptor)) descriptor,
        ];
  final seen = {for (final descriptor in scored) descriptor.id};
  final extra = <CommandDefinition>[
    for (final descriptor in registry.all)
      if (!seen.contains(descriptor.id) && matches(descriptor)) descriptor,
  ];
  if (extra.isEmpty) return scored;
  return [...scored, ...extra].take(limit).toList();
}

List<CommandDefinition> _searchRegistry(
  CommandRegistry registry,
  String query,
  int limit,
) {
  final normalized = query.trim().toLowerCase();
  if (normalized.isEmpty) {
    final sorted = registry.all.toList()
      ..sort((a, b) => a.title.compareTo(b.title));
    return sorted.take(limit).toList();
  }
  final scored = <(int, CommandDefinition)>[];
  for (final descriptor in registry.all) {
    final score = _scoreCommand(descriptor, normalized);
    if (score > 0) scored.add((score, descriptor));
  }
  scored.sort((a, b) {
    final byScore = b.$1.compareTo(a.$1);
    return byScore != 0 ? byScore : a.$2.title.compareTo(b.$2.title);
  });
  return [for (final entry in scored.take(limit)) entry.$2];
}

int _scoreCommand(CommandDefinition descriptor, String query) {
  final title = descriptor.title.toLowerCase();
  final id = descriptor.id.toLowerCase();
  if (title == query || id == query) return 1000;
  for (final alias in descriptor.aliases) {
    if (alias.toLowerCase() == query) return 900;
  }
  if (title.startsWith(query)) return 800;
  if (id.startsWith(query)) return 700;
  if (title.contains(query)) return 600;
  if (id.contains(query)) return 500;
  if (descriptor.category.toLowerCase().contains(query)) return 300;
  if (_isSubsequence(query, title)) return 200;
  if (_isSubsequence(query, id)) return 150;
  return 0;
}

bool _isSubsequence(String needle, String haystack) {
  var index = 0;
  for (var i = 0; i < haystack.length && index < needle.length; i++) {
    if (haystack[i] == needle[index]) index++;
  }
  return index == needle.length;
}
