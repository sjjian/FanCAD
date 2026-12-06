import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';
import 'package:flutter/material.dart';

import '../../commands/command_base.dart';
import '../../commands/file/dialog.dart';
import '../../l10n/l10n.dart';
import '../../services/workspace.dart';
import '../widgets/tokens.dart';
import 'block_editor_dialog.dart';
import 'cad_color_picker.dart';
import 'command_dialogs.dart';
import 'layer_editor_dialog.dart';
import 'layout_editor_dialog.dart';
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

    case 'select.query':
      final args = await _chooseSelectQuery(context, document, title);
      if (args == null || !context.mounted) return true;
      await workspace.run(descriptor.id, args: args);
      return true;

    case 'edit.justifyText':
      final ids = tab.selection.isEmpty
          ? await _pickSelectionForForm(workspace, title)
          : tab.selection.ids.toList();
      if (ids == null || ids.isEmpty || !context.mounted) return true;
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
      await workspace.run(descriptor.id, args: {'ids': ids, 'justify': align});
      return true;

    case 'edit.polylineWidth':
      final ids = tab.selection.isEmpty
          ? await _pickSelectionForForm(workspace, title)
          : tab.selection.ids.toList();
      if (ids == null || ids.isEmpty || !context.mounted) return true;
      final first = tab.document.entities
          .whereType<PolylineEntity>()
          .where((entity) => ids.contains(entity.id))
          .firstOrNull;
      if (first == null) {
        // Let the command report the mismatch in history rather than silently
        // opening a width form for objects it cannot edit.
        await workspace.run(descriptor.id, args: {'ids': ids});
        return true;
      }
      final width = await showPropertyNumberDialog(
        context,
        title: title,
        initialValue: first.constantWidth,
        nonNegative: true,
      );
      if (width == null || !context.mounted) return true;
      await workspace.run(descriptor.id, args: {'ids': ids, 'width': width});
      return true;

    case 'layer.new':
      final args = await showLayerEditor(context, document: document);
      if (args == null || !context.mounted) return true;
      await workspace.run(descriptor.id, args: args);
      return true;

    case 'layer.update':
      final layerName = await workspace.promptExistingName(
        message: l10n.prompt_enter_layer_name,
        candidates: layerCandidatesFor(document, tab.selection.ids, l10n),
        rejectMessage: (raw) => l10n.candidate_no_match_for(raw),
      );
      if (layerName == null || !context.mounted) return true;
      final layer = document.layer(layerName);
      if (layer == null) return true;
      final args = await showLayerEditor(
        context,
        document: document,
        layer: layer,
      );
      if (args == null || !context.mounted) return true;
      await workspace.run(descriptor.id, args: args);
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
      final ids = tab.selection.isEmpty
          ? await _pickSelectionForForm(workspace, title)
          : tab.selection.ids.toList();
      if (ids == null || ids.isEmpty || !context.mounted) return true;
      final values = await showArrayDialog(context, title: title);
      if (values == null || !context.mounted) return true;
      await workspace.run(
        descriptor.id,
        args: {
          'ids': ids,
          'columns': values.columns,
          'rows': values.rows,
          'columnSpacing': values.columnSpacing,
          'rowSpacing': values.rowSpacing,
        },
      );
      return true;

    case 'block.new':
      final values = await showBlockCreateDialog(context, document: document);
      if (values == null || !context.mounted) return true;
      await workspace.run(
        descriptor.id,
        args: {'name': values.name, 'description': values.description},
      );
      return true;

    case 'block.update':
      final block = await workspace.promptExistingName(
        message: l10n.prompt_enter_block_name,
        candidates: blockCandidatesFor(
          document,
          tab.selection.ids,
          l10n,
          includeXref: false,
        ),
        rejectMessage: (raw) => l10n.candidate_no_match_for(raw),
      );
      if (block == null || !context.mounted) return true;
      final current = document.blocks[block];
      if (current == null) return true;
      final values = await showBlockInfoDialog(
        context,
        document: document,
        block: current,
      );
      if (values == null || !context.mounted) return true;
      final args = <String, Object?>{'name': current.name};
      if (values.name != current.name) args['newName'] = values.name;
      if (values.description != current.description) {
        args['description'] = values.description;
      }
      if (args.length == 1) return true;
      await workspace.run(descriptor.id, args: args);
      return true;

    case 'layout.new':
      final args = await showLayoutEditor(context, document: document);
      if (args == null || !context.mounted) return true;
      await workspace.run(descriptor.id, args: args);
      return true;

    case 'layout.update':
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
      final args = await showLayoutEditor(
        context,
        document: document,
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

    case 'layer.setCurrent':
    case 'layer.toggleVisible':
    case 'layer.toggleLock':
    case 'layer.isolate':
    case 'layer.delete':
      // These ask for a layer through the hub candidate list, so the launcher
      // must not open a picker of its own.
      return false;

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

/// Collects objects for a form command that needs a selection first.
///
/// The hidden `query.` prefix keeps this helper out of search and the command
/// list, while the normal selection step gives the user the same count, Enter
/// and read-only canvas a command would.
Future<List<int>?> _pickSelectionForForm(
  Workspace workspace,
  String title,
) async {
  final registration = workspace.commands.register(
    CommandDescriptor(
      id: 'query.formSelection',
      title: title,
      description: 'Internal selection step for a form command.',
      handler: (context) async {
        final ids = await context.resolveSelection(
          'ids',
          context.commandPrompt('SELECT', context.l10n.prompt_select_objects),
        );
        if (ids.isEmpty) return const CommandResult.cancelled();
        return CommandResult.ok(data: {'ids': ids});
      },
    ),
  );
  final tabId = workspace.activeDrawing?.session.id;
  final previous = tabId == null
      ? null
      : workspace.commandRuntime.lastCommandFor(tabId);
  try {
    final result = await workspace.run('query.formSelection');
    if (!result.isOk) return null;
    return [
      for (final id in (result.data?['ids'] as List?) ?? const [])
        if (id is int) id,
    ];
  } finally {
    // Picking objects is part of this form, not a command the user ran. Leave
    // an empty Enter repeating whatever it repeated before.
    if (tabId != null) {
      workspace.commandRuntime.setLastCommand(tabId, previous);
    }
    registration.dispose();
  }
}

/// Asks for one filter field and then its value, so `select.query` opens a
/// menu instead of a command-line prompt.
Future<Map<String, Object?>?> _chooseSelectQuery(
  BuildContext context,
  CadDocument document,
  String title,
) async {
  final l10n = context.l10n;
  final field = await showCommandChoiceDialog<String>(
    context,
    title: title,
    choices: [
      CommandChoice(
        key: const Key('select-filter-layer'),
        value: 'layer',
        label: l10n.layer,
      ),
      CommandChoice(
        key: const Key('select-filter-kind'),
        value: 'kind',
        label: l10n.type,
      ),
      CommandChoice(
        key: const Key('select-filter-color'),
        value: 'color',
        label: l10n.colour,
      ),
      CommandChoice(
        key: const Key('select-filter-linetype'),
        value: 'linetype',
        label: l10n.line_type,
      ),
      CommandChoice(
        key: const Key('select-filter-lineweight'),
        value: 'lineweight',
        label: l10n.lineweight,
      ),
      CommandChoice(
        key: const Key('select-filter-block'),
        value: 'block',
        label: l10n.block,
      ),
    ],
  );
  if (field == null || !context.mounted) return null;
  switch (field) {
    case 'layer':
      final layer = await _chooseLayer(context, document, title);
      return layer == null ? null : {'layer': layer};

    case 'kind':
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
      return kind == null ? null : {'kind': kind.name};

    case 'color':
      final color = await showCadColorDialog(context);
      return color == null ? null : {'color': cadColorToJson(color)};

    case 'linetype':
      final lineType = await _chooseLineType(context, document, title);
      return lineType == null ? null : {'linetype': lineType};

    case 'lineweight':
      final weight = await _chooseLineWeight(context, title);
      return weight == null ? null : {'lineweight': weight};

    case 'block':
      final block = await _chooseBlock(context, document, title);
      return block == null ? null : {'block': block};
  }
  return null;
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
  String title, {
  bool includeXref = true,
}) {
  final blocks =
      document.insertableBlocks
          .where((block) => includeXref || !block.isXref)
          .toList()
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
