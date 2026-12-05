import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';
import 'package:flutter/material.dart';

import '../../commands/file/dialog.dart';
import '../../l10n/l10n.dart';
import '../../services/workspace.dart';
import '../widgets/tokens.dart';
import 'cad_color_picker.dart';
import 'command_dialogs.dart';
import 'layout_command_dialog.dart';
import 'property_edit_dialog.dart';
import 'style_edit_dialog.dart';

/// Runs a command clicked in a general launcher.
///
/// Commands with a dedicated form collect their values here and then take the
/// same [Workspace.run] path as every other edit. Anything without a form falls
/// through to the ordinary interactive command, so drawing and point prompts
/// keep working exactly as before.
Future<void> runCommandFromGui(
  BuildContext context,
  Workspace workspace,
  CommandDescriptor descriptor,
) async {
  final handled = await _launchHandledCommand(context, workspace, descriptor);
  if (handled || !context.mounted) return;
  await workspace.run(descriptor.id);
}

/// True when the launcher showed a form or ran the command itself.
Future<bool> _launchHandledCommand(
  BuildContext context,
  Workspace workspace,
  CommandDescriptor descriptor,
) async {
  final tab = workspace.activeDrawing;
  if (tab == null) return false;
  final document = tab.document;
  final l10n = context.l10n;
  final title = l10n.commandTitle(descriptor.id, descriptor.title);

  switch (descriptor.id) {
    case 'view.units':
      final unit = await showCommandChoiceDialog<InsUnits>(
        context,
        title: title,
        selected: document.insUnits,
        choices: [
          for (final unit in InsUnits.values)
            CommandChoice(
              key: Key('command-unit-${unit.code}'),
              value: unit,
              label: '${_unitSymbol(unit)} · ${unit.label}',
            ),
        ],
      );
      if (unit == null || !context.mounted) return true;
      if (unit == document.insUnits) return true;
      await workspace.run(descriptor.id, args: {'units': '${unit.code}'});
      return true;

    case 'select.byLayer':
      final layer = await _chooseLayer(context, document, title);
      if (layer == null || !context.mounted) return true;
      await workspace.run(descriptor.id, args: {'layer': layer});
      return true;

    case 'select.byColor':
      final color = await showCadColorDialog(context);
      if (color == null || !context.mounted) return true;
      await workspace.run(
        descriptor.id,
        args: {'color': cadColorToJson(color)},
      );
      return true;

    case 'select.byLinetype':
      final lineType = await _chooseLineType(context, document, title);
      if (lineType == null || !context.mounted) return true;
      await workspace.run(descriptor.id, args: {'linetype': lineType});
      return true;

    case 'select.byLineweight':
      final weight = await _chooseLineWeight(context, title);
      if (weight == null || !context.mounted) return true;
      await workspace.run(descriptor.id, args: {'weight': weight});
      return true;

    case 'select.byType':
      final kinds = [
        for (final kind in EntityKind.values)
          if (kind != EntityKind.unknown) kind,
      ]..sort((a, b) => a.name.compareTo(b.name));
      final kind = await showCommandChoiceDialog<EntityKind>(
        context,
        title: title,
        choices: [
          for (final kind in kinds)
            CommandChoice(
              key: Key('command-entity-${kind.name}'),
              value: kind,
              label: kind.name.toUpperCase(),
            ),
        ],
      );
      if (kind == null || !context.mounted) return true;
      await workspace.run(descriptor.id, args: {'kind': kind.name});
      return true;

    case 'select.byBlock':
      final block = await _chooseBlock(context, document, title);
      if (block == null || !context.mounted) return true;
      await workspace.run(descriptor.id, args: {'name': block});
      return true;

    case 'edit.justifyText':
      if (tab.selection.isEmpty) return false;
      final align = await showCommandChoiceDialog<String>(
        context,
        title: title,
        choices: [
          for (final key in const [
            'tl',
            'tc',
            'tr',
            'ml',
            'mc',
            'mr',
            'bl',
            'bc',
            'br',
          ])
            CommandChoice(
              key: Key('command-justify-$key'),
              value: key,
              label: key.toUpperCase(),
            ),
        ],
      );
      if (align == null || !context.mounted) return true;
      await workspace.run(
        descriptor.id,
        args: {'ids': tab.selection.ids.toList(), 'justify': align},
      );
      return true;

    case 'edit.polylineWidth':
      if (tab.selection.isEmpty) return false;
      final first = tab.document.entities
          .whereType<PolylineEntity>()
          .where((entity) => tab.selection.contains(entity.id))
          .firstOrNull;
      if (first == null) return false;
      final width = await showPropertyNumberDialog(
        context,
        title: title,
        initialValue: first.constantWidth,
        nonNegative: true,
      );
      if (width == null || !context.mounted) return true;
      await workspace.run(
        descriptor.id,
        args: {'ids': tab.selection.ids.toList(), 'width': width},
      );
      return true;

    case 'layer.new':
      final name = await showPropertyNameDialog(
        context,
        title: title,
        initialValue: _uniqueLayerName(document),
        hintText: l10n.new_name,
      );
      if (name == null || !context.mounted) return true;
      final trimmedName = name.trim();
      if (trimmedName.isEmpty) return true;
      final color = await showCadColorDialog(
        context,
        initial: const CadColor.indexed(7),
      );
      if (color == null || !context.mounted) return true;
      await workspace.run(
        descriptor.id,
        args: {'name': trimmedName, 'color': cadColorToJson(color)},
      );
      return true;

    case 'file.openRecent':
      final recent = workspace.recentFiles;
      if (recent.isEmpty) return false;
      final path = await showCommandChoiceDialog<String>(
        context,
        title: title,
        choices: [
          for (final path in recent)
            CommandChoice(
              key: Key('command-recent-$path'),
              value: path,
              label: path,
            ),
        ],
      );
      if (path == null || !context.mounted) return true;
      await workspace.run(descriptor.id, args: {'path': path});
      return true;

    case 'file.activate':
      final drawings = [
        for (final tab in workspace.tabs)
          if (!tab.isStartPage && !tab.isOpeningShell) tab,
      ];
      if (drawings.length < 2) return true;
      final session = await showCommandChoiceDialog<String>(
        context,
        title: title,
        selected: workspace.activeDrawing?.session.id,
        choices: [
          for (final tab in drawings)
            CommandChoice(
              key: Key('command-drawing-${tab.session.id}'),
              value: tab.session.id,
              label: tab.title,
            ),
        ],
      );
      if (session == null || !context.mounted) return true;
      await workspace.run(descriptor.id, args: {'id': session});
      return true;

    case 'edit.array':
      if (tab.selection.isEmpty) return false;
      final values = await showArrayDialog(context, title: title);
      if (values == null || !context.mounted) return true;
      await workspace.run(
        descriptor.id,
        args: {
          'ids': tab.selection.ids.toList(),
          'columns': values.columns,
          'rows': values.rows,
          'columnSpacing': values.columnSpacing,
          'rowSpacing': values.rowSpacing,
        },
      );
      return true;

    case 'edit.insert':
      final block = await _chooseBlock(context, document, title);
      if (block == null || !context.mounted) return true;
      await insertBlockFromGui(context, workspace, block);
      return true;

    case 'block.edit':
      final block = await _chooseBlock(context, document, title);
      if (block == null || !context.mounted) return true;
      await workspace.run(descriptor.id, args: {'name': block});
      return true;

    case 'block.rename':
      final block = await _chooseBlock(context, document, title);
      if (block == null || !context.mounted) return true;
      final next = await showPropertyNameDialog(
        context,
        title: title,
        initialValue: block,
        hintText: l10n.new_name,
      );
      if (next == null || !context.mounted) return true;
      final trimmed = next.trim();
      if (trimmed.isEmpty || trimmed == block) return true;
      await workspace.run(
        descriptor.id,
        args: {'name': block, 'newName': trimmed},
      );
      return true;

    case 'layout.pagesetup':
      final paperLayouts = [
        for (final layout in document.layouts)
          if (!layout.isModelSpace) layout,
      ];
      if (paperLayouts.isEmpty) return false;
      final layout = document.activeLayout.isModelSpace
          ? await showCommandChoiceDialog<String>(
              context,
              title: title,
              choices: [
                for (final layout in paperLayouts)
                  CommandChoice(
                    key: Key('command-layout-${layout.name}'),
                    value: layout.name,
                    label: layout.name,
                  ),
              ],
            ).then(
              (name) => paperLayouts
                  .where((layout) => layout.name == name)
                  .firstOrNull,
            )
          : document.activeLayout;
      if (layout == null || !context.mounted) return true;
      final args = await showPageSetupDialog(
        context,
        title: title,
        layout: layout,
      );
      if (args == null || !context.mounted) return true;
      await workspace.run(descriptor.id, args: args);
      return true;

    case 'layout.vpscale':
      final layout = document.activeLayout;
      if (layout.isModelSpace || layout.viewports.isEmpty) return false;
      final index = await _chooseViewport(context, layout, title);
      if (index == null || !context.mounted) return true;
      final viewport = layout.viewports[index];
      final mode = await showCommandChoiceDialog<String>(
        context,
        title: title,
        choices: [
          CommandChoice(
            key: const Key('command-viewport-fit'),
            value: 'fit',
            label: l10n.fit_to_sheet,
          ),
          CommandChoice(
            key: const Key('command-viewport-scale'),
            value: 'scale',
            label: l10n.scale,
          ),
        ],
      );
      if (mode == null || !context.mounted) return true;
      if (mode == 'fit') {
        await workspace.run(descriptor.id, args: {'index': index, 'fit': true});
        return true;
      }
      final scale = await showPropertyNumberDialog(
        context,
        title: title,
        initialValue: viewport.scale,
        positive: true,
      );
      if (scale == null || !context.mounted) return true;
      await workspace.run(
        descriptor.id,
        args: {'index': index, 'scale': scale},
      );
      return true;

    case 'layout.vplayer':
      final layout = document.activeLayout;
      if (layout.isModelSpace || layout.viewports.isEmpty) return false;
      final index = await _chooseViewport(context, layout, title);
      if (index == null || !context.mounted) return true;
      final action = await showCommandChoiceDialog<bool>(
        context,
        title: title,
        choices: [
          CommandChoice(
            key: const Key('command-vplayer-freeze'),
            value: true,
            label: l10n.freeze,
          ),
          CommandChoice(
            key: const Key('command-vplayer-thaw'),
            value: false,
            label: l10n.thaw,
          ),
        ],
      );
      if (action == null || !context.mounted) return true;
      final layer = await _chooseLayer(context, document, l10n.freeze_layers);
      if (layer == null || !context.mounted) return true;
      await workspace.run(
        descriptor.id,
        args: {'index': index, 'layers': layer, 'freeze': action},
      );
      return true;

    case 'layout.set':
    case 'layout.rename':
      final layouts = [
        for (final layout in document.layouts)
          if (descriptor.id != 'layout.rename' || !layout.isModelSpace) layout,
      ]..sort((a, b) => a.tabOrder.compareTo(b.tabOrder));
      final layout = await showCommandChoiceDialog<String>(
        context,
        title: title,
        selected: document.activeLayoutName,
        choices: [
          for (final layout in layouts)
            CommandChoice(
              key: Key('command-layout-${layout.name}'),
              value: layout.name,
              label: layout.name,
            ),
        ],
      );
      if (layout == null || !context.mounted) return true;
      if (descriptor.id == 'layout.set') {
        if (layout == document.activeLayoutName) return true;
        await workspace.run(descriptor.id, args: {'name': layout});
        return true;
      }
      final next = await showPropertyNameDialog(
        context,
        title: title,
        initialValue: layout,
        hintText: l10n.new_name,
      );
      if (next == null || !context.mounted) return true;
      final trimmed = next.trim();
      if (trimmed.isEmpty || trimmed == layout) return true;
      await workspace.run(descriptor.id, args: {'name': layout, 'to': trimmed});
      return true;

    case 'layer.setCurrent':
    case 'layer.toggleVisible':
    case 'layer.toggleLock':
    case 'layer.isolate':
    case 'layer.delete':
      final layer = await _chooseLayer(context, document, title);
      if (layer == null || !context.mounted) return true;
      await workspace.run(descriptor.id, args: {'name': layer});
      return true;

    case 'xref.attach':
      final path = await openFileDialog();
      if (path == null || !context.mounted) return true;
      await workspace.run(descriptor.id, args: {'path': path});
      return true;

    case 'annot.textstyle':
      final args = await showTextStyleEditor(
        context,
        title: title,
        document: document,
      );
      if (args == null || !context.mounted) return true;
      await workspace.run(descriptor.id, args: args);
      return true;

    case 'annot.dimstyle':
      final args = await showDimStyleEditor(
        context,
        title: title,
        document: document,
      );
      if (args == null || !context.mounted) return true;
      await workspace.run(descriptor.id, args: args);
      return true;

    case 'extensions.read':
    case 'extensions.write':
    case 'extensions.delete':
      workspace.revealPanel('extensions');
      return true;

    default:
      return false;
  }
}

String _uniqueLayerName(CadDocument document) {
  for (var index = 1; ; index++) {
    final name = 'Layer$index';
    if (document.layer(name) == null) return name;
  }
}

Future<String?> _chooseLayer(
  BuildContext context,
  CadDocument document,
  String title,
) {
  final layers = document.layers.values.toList()
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  if (layers.isEmpty) return Future<String?>.value();
  final tokens = context.tokens;
  final palette = tokens.isDark ? AciPalette.dark : AciPalette.light;
  return showCommandChoiceDialog<String>(
    context,
    title: title,
    selected: document.currentLayer,
    choices: [
      for (final layer in layers)
        CommandChoice(
          key: Key('command-layer-${layer.name}'),
          value: layer.name,
          label: layer.name,
          leading: CadColorSwatch(palette.colorOf(layer.color)),
        ),
    ],
  );
}

Future<int?> _chooseViewport(
  BuildContext context,
  Layout layout,
  String title,
) {
  if (layout.viewports.length == 1) return Future<int?>.value(0);
  final l10n = context.l10n;
  return showCommandChoiceDialog<int>(
    context,
    title: title,
    choices: [
      for (var index = 0; index < layout.viewports.length; index++)
        CommandChoice(
          key: Key('command-viewport-$index'),
          value: index,
          label:
              '${l10n.viewport} ${index + 1} · '
              '${_number(layout.viewports[index].scale)}',
        ),
    ],
  );
}

String _number(double value) {
  final text = value.toStringAsFixed(4);
  return text.contains('.') ? text.replaceFirst(RegExp(r'\.?0+$'), '') : text;
}

Future<String?> _chooseBlock(
  BuildContext context,
  CadDocument document,
  String title,
) {
  final blocks = document.insertableBlocks.toList()
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  if (blocks.isEmpty) return Future<String?>.value();
  return showCommandChoiceDialog<String>(
    context,
    title: title,
    choices: [
      for (final block in blocks)
        CommandChoice(
          key: Key('command-block-${block.name}'),
          value: block.name,
          label: block.name,
          leading: Icon(
            block.isXref ? Icons.link : Icons.widgets_outlined,
            size: FanCadTokens.iconSmall,
            color: context.tokens.textMuted,
          ),
        ),
    ],
  );
}

Future<String?> _chooseLineType(
  BuildContext context,
  CadDocument document,
  String title,
) {
  final names = <String>[];
  final seen = <String>{};
  for (final definition in document.lineTypes.values) {
    if (seen.add(definition.name.toLowerCase())) names.add(definition.name);
  }
  for (final definition in LineTypeDef.builtins) {
    if (seen.add(definition.name.toLowerCase())) names.add(definition.name);
  }
  names.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return showCommandChoiceDialog<String>(
    context,
    title: title,
    choices: [
      for (final name in ['ByLayer', 'ByBlock', ...names])
        CommandChoice(
          key: Key('command-linetype-$name'),
          value: name,
          label: name,
        ),
    ],
  );
}

Future<String?> _chooseLineWeight(BuildContext context, String title) {
  final weights = <int>[
    LineWeight.byLayer,
    LineWeight.byBlock,
    LineWeight.byDefault,
    LineWeight.zero,
    ...LineWeight.dwgLayerWeights.where((weight) => weight > 0),
  ];
  return showCommandChoiceDialog<String>(
    context,
    title: title,
    choices: [
      for (final weight in weights)
        CommandChoice(
          key: Key('command-lineweight-$weight'),
          value: _lineWeightArgument(weight),
          label: _lineWeightLabel(context, weight),
        ),
    ],
  );
}

String _lineWeightLabel(BuildContext context, int weight) {
  final l10n = context.l10n;
  if (weight == LineWeight.byLayer) return l10n.by_layer;
  if (weight == LineWeight.byBlock) return l10n.by_block;
  if (weight == LineWeight.byDefault) return l10n.default_value;
  if (weight == LineWeight.zero) return l10n.hairline;
  return '${LineWeight.toMillimetres(weight)} mm';
}

String _lineWeightArgument(int weight) => switch (weight) {
  LineWeight.byLayer => 'ByLayer',
  LineWeight.byBlock => 'ByBlock',
  LineWeight.byDefault => 'Default',
  LineWeight.zero => 'hairline',
  _ => '${LineWeight.toMillimetres(weight)}mm',
};

String _unitSymbol(InsUnits unit) => switch (unit) {
  InsUnits.unitless => '—',
  InsUnits.inches => 'in',
  InsUnits.feet => 'ft',
  InsUnits.miles => 'mi',
  InsUnits.millimeters => 'mm',
  InsUnits.centimeters => 'cm',
  InsUnits.meters => 'm',
  InsUnits.kilometers => 'km',
};
