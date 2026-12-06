import 'dart:async';
import 'dart:math' as math;

import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../commands/edit/helpers.dart';
import '../../l10n/l10n.dart';
import '../../models/command_session.dart';
import '../../services/command/command_runs.dart';
import '../../services/workspace.dart';
import '../widgets/tokens.dart';
import '../widgets/widgets.dart';
import 'cad_color_picker.dart';
import 'property_menu.dart';

/// Editor popups stay compact instead of inheriting the whole sidebar width.
const _propertyMenuMaxWidth = 220.0;

/// The properties panel.
///
/// Shows the intersection of the selection: a field that differs across the
/// selected objects reads `*Varies*` rather than showing the first value, which
/// is the difference between a panel you can trust and one that silently
/// misreports what you have selected.
class PropertiesPanel extends ConsumerWidget {
  const PropertiesPanel({super.key, required this.workspace});

  final Workspace workspace;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeId = ref.watch(
      workspaceNotifierProvider.select((s) => s.active?.id),
    );
    final tab = workspace.active;
    if (tab == null || tab.isStartPage || tab.isOpeningShell) {
      return Column(
        children: [
          PanelHeader(
            title: context.l10n.properties,
            actions: [
              FanCadIconButton(
                key: const Key('property-edit-object'),
                icon: Icons.edit_outlined,
                size: PanelHeader.actionSize,
                iconSize: PanelHeader.compactActionIconSize,
                tooltip: context.l10n.no_drawing_open,
                enabled: false,
                onPressed: null,
              ),
            ],
          ),
          Expanded(child: _placeholder(context, context.l10n.no_drawing_open)),
        ],
      );
    }
    if (activeId != null) {
      ref.watch(
        documentTabNotifierProvider(
          activeId,
        ).select((s) => (s.contentEpoch, s.selectionEpoch)),
      );
    }
    final commandRunning =
        activeId != null &&
        ref.watch(
          commandViewProvider(activeId).select(
            (s) =>
                s.phase == CommandSessionPhase.collecting ||
                s.phase == CommandSessionPhase.executing,
          ),
        );
    return _propertiesBody(context, tab, commandRunning: commandRunning);
  }

  Widget _propertiesBody(
    BuildContext context,
    DocumentTab tab, {
    required bool commandRunning,
  }) {
    final ids = tab.selection.ids.toList();
    final entities = <CadEntity>[
      for (final id in ids) ?tab.document.entity(id),
    ];

    return Column(
      children: [
        PanelHeader(
          title: context.l10n.properties,
          actions: [
            _objectEditAction(
              context,
              tab,
              entities,
              commandRunning: commandRunning,
            ),
          ],
        ),
        Expanded(
          child: entities.isEmpty
              ? FanCadEmpty(
                  icon: tab.document.entityCount == 0
                      ? Icons.inbox_outlined
                      : Icons.touch_app_outlined,
                  message: tab.document.entityCount == 0
                      ? context.l10n.drawing_empty_inspect
                      : context.l10n.click_object_inspect,
                  detail: tab.document.entityCount == 0
                      ? null
                      : tab.document.entityCount == 1
                      ? context.l10n.objects_in_drawing_one
                      : context.l10n.objects_in_drawing_many(
                          tab.document.entityCount,
                        ),
                )
              : ListView(
                  padding: const EdgeInsets.only(bottom: FanCadTokens.space4),
                  children: [
                    PanelSection(
                      title: _selectionTitle(entities),
                      children: _generalRows(context, tab, entities),
                    ),
                    if (entities.length == 1 && entities.first is AttdefEntity)
                      PanelSection(
                        title: context.l10n.attributes,
                        children: _attdefRows(
                          context,
                          tab,
                          entities.first as AttdefEntity,
                        ),
                      ),
                    if (entities.length == 1)
                      PanelSection(
                        title: context.l10n.geometry,
                        children: _geometryRows(context, tab, entities.first),
                      ),
                    PanelSection(
                      title: context.l10n.measurements,
                      children: _measurementRows(context, tab, entities),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  static String _titleFor(CadEntity entity) => entity.displayId;

  static String _selectionTitle(List<CadEntity> entities) {
    if (entities.length == 1) return _titleFor(entities.first);
    final counts = <String, int>{};
    for (final entity in entities) {
      counts.update(entity.kind.name, (n) => n + 1, ifAbsent: () => 1);
    }
    final parts = [
      for (final entry in counts.entries)
        '${entry.value} ${_plural(entry.key, entry.value)}',
    ];
    return '${entities.length} objects · ${parts.join(', ')}';
  }

  static String _plural(String kind, int count) {
    if (count == 1) return kind;
    if (kind.endsWith('s') || kind.endsWith('x')) return kind;
    return '${kind}s';
  }

  void _copied(BuildContext context, String text) =>
      workspace.notify(context.l10n.copied_text(text));

  /// The object-level editor for the one selected object, when it has one.
  ///
  /// Text-like objects and dimensions share the canvas text editor; a block
  /// reference opens the same attribute window as a canvas double-click.
  Widget _objectEditAction(
    BuildContext context,
    DocumentTab tab,
    List<CadEntity> entities, {
    required bool commandRunning,
  }) {
    final entity = entities.length == 1 ? entities.first : null;
    final editor = entity == null || commandRunning
        ? null
        : tab.document.isLayerEditable(entity.props.layer)
        ? objectEditorFor(entity, document: tab.document)
        : null;
    final tooltip = editor == null
        ? context.l10n.select_single_editable_object
        : switch (editor) {
            ObjectEditor.text => context.l10n.command_edit_text_content,
            ObjectEditor.attdef => context.l10n.command_edit_attdef,
            ObjectEditor.attributes => context.l10n.command_edit_attedit,
            ObjectEditor.block => context.l10n.edit_block_reference,
            ObjectEditor.hatch => context.l10n.command_edit_hatch,
          };
    return FanCadIconButton(
      key: const Key('property-edit-object'),
      icon: Icons.edit_outlined,
      size: PanelHeader.actionSize,
      iconSize: PanelHeader.compactActionIconSize,
      tooltip: tooltip,
      enabled: editor != null,
      onPressed: editor == null
          ? null
          : () {
              switch (editor) {
                case ObjectEditor.attributes:
                case ObjectEditor.block:
                  workspace.requestAttributeEdit(entity!.id);
                case ObjectEditor.hatch:
                  workspace.requestHatchEdit(entity!.id);
                case ObjectEditor.text:
                case ObjectEditor.attdef:
                  workspace.requestTextEdit(entity!.id);
              }
            },
    );
  }

  List<Widget> _generalRows(
    BuildContext context,
    DocumentTab tab,
    List<CadEntity> entities,
  ) {
    final tokens = context.tokens;
    final l10n = context.l10n;
    final layer = _shared(entities, (entity) => entity.props.layer);
    final color = _shared(entities, (entity) => entity.props.color);
    final colorLabel = color == null ? null : _colourCaption(color);
    final lineType = _shared(entities, (entity) => entity.props.lineType);
    final lineWeight = _shared(entities, (entity) => entity.props.lineWeight);
    final swatch = _colorSwatch(tab, entities, color, tokens);
    final ids = [for (final entity in entities) entity.id];
    // A locked layer stays selectable so it can be inspected, but every
    // property that would write to the drawing is disabled as a group. Partial
    // edits across a mixed selection are harder to explain than an all-or-
    // nothing row.
    final editable = entities.every(
      (entity) => tab.document.isLayerEditable(entity.props.layer),
    );
    final palette = tokens.isDark ? AciPalette.dark : AciPalette.light;
    final layers = tab.document.layers.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final lineTypes = _lineTypeNames(tab.document);
    final quickColours = {
      for (var index = 1; index <= 9; index++) CadColor.indexed(index),
    };
    final extraColour =
        color != null && !color.isInherited && !quickColours.contains(color)
        ? color
        : null;
    return [
      _menuRow<String>(
        key: const Key('property-layer'),
        enabled: editable,
        label: l10n.layer,
        copyText: layer,
        value: Text(layer ?? l10n.varies),
        sections: [
          PropertyMenuSection(
            options: [
              for (final definition in layers)
                PropertyMenuOption(
                  key: Key('property-layer-${definition.name}'),
                  value: definition.name,
                  label: definition.name,
                  checked: definition.name == layer,
                  leading: CadColorSwatch(palette.colorOf(definition.color)),
                ),
            ],
          ),
        ],
        onSelected: (context, name) async {
          if (name == layer) return;
          await _runForTab(tab, 'edit.changeLayer', {
            'ids': ids,
            'layer': name,
          }, keepSelection: ids);
        },
      ),
      _menuRow<_ColourChoice>(
        key: const Key('property-colour'),
        enabled: editable,
        label: l10n.colour,
        copyText: colorLabel,
        value: Row(
          children: [
            if (swatch != null) ...[
              CadColorSwatch(swatch, size: 10),
              const SizedBox(width: FanCadTokens.space2),
            ],
            Flexible(
              child: Text(
                colorLabel ?? l10n.varies,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        searchable: false,
        sections: [
          PropertyMenuSection(
            options: [
              PropertyMenuOption(
                key: const Key('property-colour-by-layer'),
                value: const _ColourChoice.color(CadColor.byLayer()),
                label: l10n.by_layer,
                checked: color?.kind == ColorKind.byLayer,
                leading: Icon(
                  Icons.layers_outlined,
                  size: FanCadTokens.iconSmall,
                  color: tokens.textMuted,
                ),
              ),
              PropertyMenuOption(
                key: const Key('property-colour-by-block'),
                value: const _ColourChoice.color(CadColor.byBlock()),
                label: l10n.by_block,
                checked: color?.kind == ColorKind.byBlock,
                leading: Icon(
                  Icons.inventory_2_outlined,
                  size: FanCadTokens.iconSmall,
                  color: tokens.textMuted,
                ),
              ),
            ],
          ),
          PropertyMenuSection(
            options: [
              for (var index = 1; index <= 9; index++)
                PropertyMenuOption(
                  key: Key('property-colour-$index'),
                  value: _ColourChoice.color(CadColor.indexed(index)),
                  label: '$index',
                  checked: color == CadColor.indexed(index),
                  leading: CadColorSwatch(palette.indexed(index)),
                ),
              if (extraColour != null)
                PropertyMenuOption(
                  key: const Key('property-colour-current'),
                  value: _ColourChoice.color(extraColour),
                  label: _colourCaption(extraColour),
                  checked: true,
                  leading: CadColorSwatch(palette.colorOf(extraColour)),
                ),
            ],
          ),
          PropertyMenuSection(
            options: [
              PropertyMenuOption(
                key: const Key('property-colour-more'),
                value: const _ColourChoice.more(),
                label: l10n.more_colours,
                leading: Icon(
                  Icons.palette_outlined,
                  size: FanCadTokens.iconSmall,
                  color: tokens.textMuted,
                ),
              ),
            ],
          ),
        ],
        onSelected: (context, choice) async {
          if (choice.more) {
            final picked = await showCadColorFlyout(context, initial: color);
            if (picked == null || !context.mounted || picked == color) return;
            await _runForTab(tab, 'edit.changeColor', {
              'ids': ids,
              'color': cadColorToJson(picked),
            }, keepSelection: ids);
            return;
          }
          final picked = choice.color!;
          if (picked == color) return;
          await _runForTab(tab, 'edit.changeColor', {
            'ids': ids,
            'color': cadColorToJson(picked),
          }, keepSelection: ids);
        },
      ),
      _menuRow<String>(
        key: const Key('property-line-type'),
        enabled: editable,
        label: l10n.line_type,
        copyText: lineType,
        value: Text(lineType ?? l10n.varies),
        sections: [
          PropertyMenuSection(
            options: [
              for (final name in const ['ByLayer', 'ByBlock'])
                PropertyMenuOption(
                  key: Key('property-line-type-$name'),
                  value: name,
                  label: name == 'ByLayer' ? l10n.by_layer : l10n.by_block,
                  checked: lineType?.toLowerCase() == name.toLowerCase(),
                ),
            ],
          ),
          PropertyMenuSection(
            options: [
              for (final name in lineTypes)
                PropertyMenuOption(
                  key: Key('property-line-type-$name'),
                  value: name,
                  label: name,
                  checked: lineType?.toLowerCase() == name.toLowerCase(),
                ),
            ],
          ),
        ],
        onSelected: (context, name) async {
          if (name == lineType) return;
          await _runForTab(tab, 'edit.changeLinetype', {
            'ids': ids,
            'linetype': name,
          }, keepSelection: ids);
        },
      ),
      _lineWeightMenuRow(
        tab: tab,
        ids: ids,
        current: lineWeight,
        enabled: editable,
        label: l10n.lineweight,
        copyText: lineWeight == null ? null : _lineWeight(l10n, lineWeight),
        value: lineWeight == null ? l10n.varies : _lineWeight(l10n, lineWeight),
      ),
    ];
  }

  Widget _menuRow<T>({
    Key? key,
    required String label,
    required String? copyText,
    required Widget value,
    required List<PropertyMenuSection<T>> sections,
    bool? searchable,
    bool enabled = true,
    required FutureOr<void> Function(BuildContext context, T value) onSelected,
  }) {
    return Builder(
      builder: (rowContext) => PropertyRow(
        key: key,
        label: label,
        isEditable: enabled,
        locked: !enabled,
        copyText: copyText,
        onCopied: (text) => _copied(rowContext, text),
        value: value,
        onTap: enabled
            ? () async {
                final chosen = await showPropertyMenu<T>(
                  rowContext,
                  sections: sections,
                  searchable: searchable,
                );
                if (chosen == null || !rowContext.mounted) return;
                await onSelected(rowContext, chosen);
              }
            : null,
      ),
    );
  }

  Widget _lineWeightMenuRow({
    required DocumentTab tab,
    required List<int> ids,
    required int? current,
    required String label,
    required String? copyText,
    required String value,
    bool enabled = true,
  }) {
    return Builder(
      builder: (rowContext) => PropertyRow(
        key: const Key('property-lineweight'),
        label: label,
        isEditable: enabled,
        locked: !enabled,
        copyText: copyText,
        onCopied: (text) => _copied(rowContext, text),
        value: Text(value),
        onTap: enabled
            ? () => _openMenu<int>(
                rowContext,
                (context) => [
                  PopupMenuItem<int>(
                    enabled: false,
                    height: _LineWeightMenu.height,
                    padding: EdgeInsets.zero,
                    child: _LineWeightMenu(
                      current: current,
                      onSelected: (weight) => Navigator.of(context).pop(weight),
                    ),
                  ),
                ],
                (context, weight) async {
                  if (weight == current || !identical(workspace.active, tab)) {
                    return;
                  }
                  await _runForTab(tab, 'edit.changeLineweight', {
                    'ids': ids,
                    'weight': _lineWeightArgument(weight),
                  }, keepSelection: ids);
                },
              )
            : null,
      ),
    );
  }

  Future<void> _openMenu<T>(
    BuildContext context,
    List<PopupMenuEntry<T>> Function(BuildContext context) itemBuilder,
    FutureOr<void> Function(BuildContext context, T value) onSelected,
  ) async {
    final chosen = await showPropertyFlyout<T>(
      context,
      items: itemBuilder(context),
      width: _propertyMenuMaxWidth,
    );
    if (chosen == null || !context.mounted) return;
    await onSelected(context, chosen);
  }

  Future<void> _runForTab(
    DocumentTab tab,
    String command,
    Map<String, Object?> args, {
    List<int>? keepSelection,
  }) async {
    if (!identical(workspace.active, tab)) return;
    await workspace.run(command, args: args);
    // A rejected command still cancels its input, which clears the select
    // tool's set. Property edits should leave their targets on screen so a
    // locked-layer failure can be inspected or retried.
    if (keepSelection != null &&
        identical(workspace.active, tab) &&
        keepSelection.any((id) => tab.document.entity(id) != null)) {
      tab.session.selection.replace(keepSelection);
    }
  }

  static List<String> _lineTypeNames(CadDocument document) {
    final names = <String>[];
    final seen = <String>{};
    for (final definition in document.lineTypes.values) {
      if (seen.add(definition.name.toLowerCase())) names.add(definition.name);
    }
    for (final definition in LineTypeDef.builtins) {
      if (seen.add(definition.name.toLowerCase())) names.add(definition.name);
    }
    names.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return names;
  }

  static String _lineWeightArgument(int weight) => switch (weight) {
    LineWeight.byLayer => 'ByLayer',
    LineWeight.byBlock => 'ByBlock',
    LineWeight.byDefault => 'Default',
    LineWeight.zero => 'hairline',
    _ => '${LineWeight.toMillimetres(weight)}mm',
  };

  static String _colourCaption(CadColor color) => switch (color.kind) {
    ColorKind.byLayer => 'ByLayer',
    ColorKind.byBlock => 'ByBlock',
    ColorKind.indexed => '${color.value}',
    ColorKind.trueColor => '#${color.value.toRadixString(16).padLeft(6, '0')}',
  };

  PropertyRow _read(
    BuildContext context,
    String label,
    String text, {
    String? key,
    bool locked = false,
  }) => PropertyRow(
    key: key == null ? null : Key(key),
    label: label,
    value: Text(text),
    copyText: text,
    locked: locked,
    onCopied: (value) => _copied(context, value),
  );

  /// Attribute tags and values often still carry MTEXT or `\U+` codes. The
  /// row shows the glyphs, the same way text content does.
  String _shownAttribute(String raw) =>
      decodeMTextPlain(expandDxfTextCodes(raw));

  List<Widget> _attdefRows(
    BuildContext context,
    DocumentTab tab,
    AttdefEntity entity,
  ) {
    final l10n = context.l10n;
    final value = textEditFieldValue(entity, document: tab.document);
    return [
      _read(
        context,
        l10n.attribute_tag,
        _shownAttribute(entity.tag),
        key: 'property-attdef-tag',
      ),
      _read(
        context,
        l10n.attribute_prompt,
        _shownAttribute(entity.prompt),
        key: 'property-attdef-prompt',
      ),
      _read(
        context,
        l10n.attribute_default,
        value,
        key: 'property-attdef-default',
      ),
    ];
  }

  List<Widget> _insertAttributeRows(
    BuildContext context,
    DocumentTab tab,
    InsertEntity entity,
  ) {
    final defs = tab.document.attdefsOf(entity.blockName);
    final locked = !tab.document.isLayerEditable(entity.props.layer);
    // Attribute values are edited in the attribute window, the same way a
    // canvas double-click opens it. The panel only summarizes them, like the
    // ATTDEF rows above.
    return [
      for (final def in defs)
        _read(
          context,
          _shownAttribute(def.tag),
          _shownAttribute(entity.attributeValue(def.tag, def.defaultValue)),
          key: 'property-insert-attr-${def.tag}',
          locked: locked,
        ),
    ];
  }

  List<Widget> _textGeometryRows(
    BuildContext context,
    DocumentTab tab,
    TextLike entity,
  ) {
    final l10n = context.l10n;
    final justify = textJustifyKeyOf(entity);
    return [
      // An ATTDEF's default is edited in its own Attributes section.
      if (entity is! AttdefEntity)
        _read(
          context,
          l10n.contents,
          textEditFieldValue(entity, document: tab.document),
          key: 'property-text-contents',
        ),
      _read(context, l10n.position, _point(entity.position)),
      _read(
        context,
        l10n.height,
        _number(entity.height),
        key: 'property-text-height',
      ),
      if (entity.columnWidth case final width?)
        _read(
          context,
          l10n.column_width,
          _number(width),
          key: 'property-text-column-width',
        ),
      _read(
        context,
        l10n.rotation,
        '${_number(entity.rotation * 180 / math.pi)}°',
        key: 'property-text-rotation',
      ),
      _read(context, l10n.style, entity.styleName, key: 'property-text-style'),
      if (justify != null)
        _read(
          context,
          l10n.justify,
          justify.toUpperCase(),
          key: 'property-text-justify',
        ),
      if (entity.widthFactor case final factor?)
        _read(
          context,
          l10n.width_factor,
          _number(factor),
          key: 'property-text-width-factor',
        ),
      if (entity.obliqueAngle case final angle?)
        _read(
          context,
          l10n.oblique,
          '${_number(angle * 180 / math.pi)}°',
          key: 'property-text-oblique',
        ),
    ];
  }

  List<Widget> _constructionRows(
    BuildContext context,
    Vec2 origin,
    Vec2 direction,
  ) {
    final l10n = context.l10n;
    return [
      _read(context, l10n.origin, _point(origin)),
      _read(
        context,
        l10n.direction,
        '${_number(direction.angle * 180 / math.pi)}°',
      ),
    ];
  }

  List<Widget> _geometryRows(
    BuildContext context,
    DocumentTab tab,
    CadEntity entity,
  ) {
    final l10n = context.l10n;
    switch (entity) {
      case LineEntity(:final start, :final end, :final length):
        final delta = end - start;
        return [
          _read(context, l10n.start, _point(start)),
          _read(context, l10n.end, _point(end)),
          _read(context, l10n.length, _number(length)),
          _read(
            context,
            l10n.angle,
            '${_number(delta.angle * 180 / math.pi)}°',
          ),
        ];
      case CircleEntity(:final center, :final radius):
        return [
          _read(context, l10n.centre, _point(center)),
          _read(context, l10n.radius, _number(radius)),
          _read(context, l10n.diameter, _number(radius * 2)),
          _read(context, l10n.circumference, _number(2 * math.pi * radius)),
        ];
      case ArcEntity(:final center, :final radius):
        return [
          _read(context, l10n.centre, _point(center)),
          _read(context, l10n.radius, _number(radius)),
          _read(
            context,
            l10n.start_angle,
            '${_number(entity.startAngle * 180 / math.pi)}°',
          ),
          _read(
            context,
            l10n.end_angle,
            '${_number(entity.endAngle * 180 / math.pi)}°',
          ),
          _read(
            context,
            l10n.total_angle,
            '${_number(entity.sweep * 180 / math.pi)}°',
          ),
        ];
      case EllipseEntity(:final center, :final majorAxis, :final ratio):
        final major = majorAxis.length;
        return [
          _read(context, l10n.ellipse_centre, _point(center)),
          _read(context, l10n.major_radius, _number(major)),
          _read(context, l10n.minor_radius, _number(major * ratio)),
          _read(
            context,
            l10n.rotation,
            '${_number(majorAxis.angle * 180 / math.pi)}°',
          ),
          if (!entity.isFullEllipse) ...[
            _read(
              context,
              l10n.start_angle,
              '${_number(entity.startParam * 180 / math.pi)}°',
            ),
            _read(
              context,
              l10n.end_angle,
              '${_number(entity.endParam * 180 / math.pi)}°',
            ),
          ],
        ];
      case SplineEntity():
        return [
          _read(context, l10n.degree, '${entity.degree}'),
          _read(context, l10n.control_points, '${entity.controlPointCount}'),
          if (entity.fitPointCount > 0)
            _read(context, l10n.fit_points, '${entity.fitPointCount}'),
          _read(context, l10n.closed, entity.closed ? l10n.yes : l10n.no),
          _read(context, l10n.length, _number(EditOperations.lengthOf(entity))),
        ];
      case LeaderEntity(:final vertices, :final hasArrowHead):
        final points = [
          for (var i = 0; i + 1 < vertices.length; i += 2)
            Vec2(vertices[i], vertices[i + 1]),
        ];
        return [
          _read(context, l10n.vertices, '${points.length}'),
          if (points.isNotEmpty)
            _read(context, l10n.start, _point(points.first)),
          if (points.length > 1) _read(context, l10n.end, _point(points.last)),
          _read(context, l10n.arrow_head, hasArrowHead ? l10n.yes : l10n.no),
        ];
      case SolidEntity(:final corners):
        return [
          _read(context, l10n.vertices, '${corners.length}'),
          for (var i = 0; i < corners.length; i++)
            _read(
              context,
              l10n.corner(i + 1),
              _point(corners[i]),
              key: 'property-solid-corner-${i + 1}',
            ),
        ];
      case RayEntity(:final origin, :final direction):
        return _constructionRows(context, origin, direction);
      case XLineEntity(:final origin, :final direction):
        return _constructionRows(context, origin, direction);
      case ImageEntity(:final reference, :final origin):
        return [
          _read(context, l10n.position, _point(origin)),
          _read(context, l10n.width, _number(entity.uVector.length)),
          _read(context, l10n.height, _number(entity.vVector.length)),
          _read(
            context,
            l10n.rotation,
            '${_number(entity.uVector.angle * 180 / math.pi)}°',
          ),
          _read(context, l10n.path, reference, key: 'property-image-path'),
        ];
      case WipeoutEntity():
        final box = tab.document.boundsOfEntity(entity);
        return [
          _read(context, l10n.vertices, '${entity.vertexCount}'),
          if (box.isNotEmpty) ...[
            _read(context, l10n.min, _point(box.min)),
            _read(context, l10n.max, _point(box.max)),
            _read(
              context,
              l10n.size,
              '${_number(box.width)} × ${_number(box.height)}',
            ),
          ],
        ];
      case RegionEntity():
        final geometry = entity.geometry;
        final loops = geometry.components.fold(
          0,
          (count, component) => count + 1 + component.holes.length,
        );
        return [
          _read(context, l10n.area, _number(geometry.signedArea.abs())),
          _read(context, l10n.perimeter, _number(geometry.pathLength)),
          _read(context, l10n.boundaries, '$loops'),
        ];
      case ShapeEntity():
        return [
          _read(context, l10n.style, entity.styleName),
          _read(context, l10n.shape_number, '${entity.shapeNumber}'),
          _read(context, l10n.position, _point(entity.position)),
          _read(context, l10n.size, _number(entity.size)),
          _read(
            context,
            l10n.rotation,
            '${_number(entity.rotation * 180 / math.pi)}°',
          ),
        ];
      case UnknownEntity(:final originalType, :final proxyBounds):
        final box = proxyBounds.isNotEmpty
            ? proxyBounds
            : tab.document.boundsOfEntity(entity);
        return [
          _read(context, l10n.type, originalType, key: 'property-unknown-type'),
          if (box.isNotEmpty) ...[
            _read(context, l10n.min, _point(box.min)),
            _read(context, l10n.max, _point(box.max)),
            _read(
              context,
              l10n.size,
              '${_number(box.width)} × ${_number(box.height)}',
            ),
          ],
        ];
      case PolylineEntity():
        return [
          _read(context, l10n.vertices, '${entity.vertexCount}'),
          _read(context, l10n.closed, entity.closed ? l10n.yes : l10n.no),
          _read(context, l10n.length, _number(EditOperations.lengthOf(entity))),
        ];
      case TextLike():
        return _textGeometryRows(context, tab, entity);
      case InsertEntity(:final blockName, :final position):
        return [
          _read(context, l10n.block, blockName),
          ..._insertAttributeRows(context, tab, entity),
          _read(context, l10n.insertion_point, _point(position)),
          _read(
            context,
            l10n.scale,
            '${_number(entity.scale.x)}, ${_number(entity.scale.y)}',
          ),
          _read(
            context,
            l10n.rotation,
            '${_number(entity.rotation * 180 / math.pi)}°',
          ),
        ];
      case PointEntity(:final position):
        return [_read(context, l10n.position, _point(position))];
      case HatchEntity(:final patternName, :final solid):
        return [
          _read(context, l10n.scale, _number(entity.patternScale)),
          _read(
            context,
            l10n.angle,
            '${_number(entity.patternAngle * 180 / math.pi)}°',
          ),
          _read(context, l10n.pattern, patternName),
          _read(context, l10n.solid_fill, solid ? l10n.yes : l10n.no),
          _read(context, l10n.boundaries, '${entity.loops.length}'),
        ];
      case DimensionEntity(:final measurement):
        final rotation = textRotationOf(entity, document: tab.document);
        return [
          _read(context, l10n.measurement, _number(measurement)),
          _read(
            context,
            l10n.text,
            textEditFieldValue(entity, document: tab.document),
            key: 'property-dimension-text',
          ),
          if (rotation != null)
            _read(
              context,
              l10n.rotation,
              '${_number(rotation * 180 / math.pi)}°',
              key: 'property-dimension-rotation',
            ),
          _read(context, l10n.style, entity.styleName),
        ];
    }
  }

  List<Widget> _measurementRows(
    BuildContext context,
    DocumentTab tab,
    List<CadEntity> entities,
  ) {
    var length = 0.0;
    var area = 0.0;
    var box = const Bounds2.empty();
    for (final entity in entities) {
      length += EditOperations.lengthOf(entity);
      area += EditOperations.areaOf(entity).abs();
      box = box.union(tab.document.boundsOfEntity(entity));
    }
    final l10n = context.l10n;
    return [
      _read(context, l10n.total_length, _number(length)),
      if (area > 0) _read(context, l10n.total_area, _number(area)),
      if (box.isNotEmpty) ...[
        _read(context, l10n.min, _point(box.min)),
        _read(context, l10n.max, _point(box.max)),
        _read(
          context,
          l10n.size,
          '${_number(box.width)} × ${_number(box.height)}',
        ),
      ],
    ];
  }

  /// The value shared by every entity, or null when they differ.
  static T? _shared<T>(
    List<CadEntity> entities,
    T Function(CadEntity entity) read,
  ) {
    if (entities.isEmpty) return null;
    final first = read(entities.first);
    for (final entity in entities.skip(1)) {
      if (read(entity) != first) return null;
    }
    return first;
  }

  static String _point(Vec2 point) =>
      '${_number(point.x)}, ${_number(point.y)}';

  static String _number(double value) {
    if (!value.isFinite) return '—';
    // Four places is enough for millimetre drawings without turning every row
    // into a wall of trailing zeros.
    final text = value.toStringAsFixed(4);
    return text.contains('.') ? text.replaceFirst(RegExp(r'\.?0+$'), '') : text;
  }

  static Color? _colorSwatch(
    DocumentTab tab,
    List<CadEntity> entities,
    CadColor? color,
    FanCadTokens tokens,
  ) {
    if (color == null || color.kind == ColorKind.byBlock) return null;
    var resolved = color;
    if (color.kind == ColorKind.byLayer) {
      final layer = _shared(entities, (entity) => entity.props.layer);
      if (layer == null) return null;
      final definition = tab.document.layer(layer);
      if (definition == null) return null;
      resolved = definition.color;
    }
    final palette = tokens.isDark ? AciPalette.dark : AciPalette.light;
    return palette.colorOf(resolved);
  }

  static String _lineWeight(AppLocalizations l10n, int weight) {
    if (weight == LineWeight.byLayer) return l10n.by_layer;
    if (weight == LineWeight.byBlock) return l10n.by_block;
    if (weight == LineWeight.byDefault) return l10n.default_value;
    if (weight == LineWeight.zero) return l10n.hairline;
    final mm = LineWeight.toMillimetres(weight);
    final text = mm == mm.roundToDouble() ? mm.toStringAsFixed(0) : '$mm';
    return '$text mm';
  }

  static Widget _placeholder(BuildContext context, String message) =>
      FanCadEmpty(message: message);
}

/// A compact lineweight grid: four inherited values then the standard weights
/// in three columns. A single-column menu with every DXF weight ran the full
/// height of the sidebar.
class _LineWeightMenu extends StatelessWidget {
  const _LineWeightMenu({required this.current, required this.onSelected});

  static const double height = 300;

  final int? current;
  final ValueChanged<int> onSelected;

  static const _special = [
    LineWeight.byLayer,
    LineWeight.byBlock,
    LineWeight.byDefault,
    LineWeight.zero,
  ];

  @override
  Widget build(BuildContext context) {
    final standards = [
      for (final weight in LineWeight.dwgLayerWeights)
        if (weight > 0) weight,
    ];
    return Padding(
      padding: const EdgeInsets.all(FanCadTokens.space2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _grid(context, _special, columns: 2),
          const SizedBox(height: FanCadTokens.space1),
          const FanCadHairline(strong: false),
          const SizedBox(height: FanCadTokens.space1),
          _grid(context, standards, columns: 3),
        ],
      ),
    );
  }

  Widget _grid(BuildContext context, List<int> values, {required int columns}) {
    final rows = <Widget>[];
    for (var start = 0; start < values.length; start += columns) {
      final row = values.skip(start).take(columns).toList();
      rows.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: Row(
            children: [
              for (var index = 0; index < columns; index++)
                Expanded(
                  child: index < row.length
                      ? _cell(context, row[index])
                      : const SizedBox.shrink(),
                ),
            ],
          ),
        ),
      );
    }
    return Column(mainAxisSize: MainAxisSize.min, children: rows);
  }

  Widget _cell(BuildContext context, int weight) {
    final tokens = context.tokens;
    final selected = weight == current;
    final l10n = context.l10n;
    final mm = LineWeight.toMillimetres(weight);
    return Padding(
      padding: const EdgeInsets.all(1),
      child: Material(
        color: selected ? tokens.selection : Colors.transparent,
        borderRadius: BorderRadius.circular(FanCadTokens.radiusSmall),
        child: InkWell(
          key: Key('property-lineweight-$weight'),
          onTap: () => onSelected(weight),
          borderRadius: BorderRadius.circular(FanCadTokens.radiusSmall),
          child: Container(
            height: 24,
            padding: const EdgeInsets.symmetric(
              horizontal: FanCadTokens.space1,
            ),
            decoration: BoxDecoration(
              border: Border.all(
                color: selected ? tokens.accent : tokens.border,
              ),
              borderRadius: BorderRadius.circular(FanCadTokens.radiusSmall),
            ),
            child: Row(
              children: [
                if (weight > 0) ...[
                  SizedBox(
                    width: 16,
                    child: Center(
                      child: Container(
                        width: 16,
                        height: math.max(1, math.min(4, mm * 5)),
                        color: tokens.textMuted,
                      ),
                    ),
                  ),
                  const SizedBox(width: FanCadTokens.space1),
                ],
                Expanded(
                  child: Text(
                    PropertiesPanel._lineWeight(l10n, weight),
                    style: tokens.labelStyle.copyWith(
                      fontSize: 10.5,
                      color: selected ? tokens.text : tokens.textMuted,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A short-menu colour, or the request to open the full picker.
class _ColourChoice {
  const _ColourChoice.color(CadColor this.color) : more = false;
  const _ColourChoice.more() : color = null, more = true;

  final CadColor? color;
  final bool more;
}
