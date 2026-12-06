import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Color;

import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;

import '../../models/workspace.dart';
import '../command.dart';
import '../command_base.dart';
import '../file/dialog.dart';
import 'layout_helpers.dart';

const _category = 'Output';

const _spec = CommandSpec(
  id: 'print.export',
  title: 'Export',
  category: _category,
  description:
      'Opens the export pane. Pass path to write the file now. '
      'A headless png export with no path returns the picture instead of a file. '
      'Optional format (svg, pdf, png, jpg), scope (extents, view, window, or selection), '
      'and layers. The file extension picks the format when format is omitted. '
      'corner1 and corner2 set a one-shot window and override scope.',
  inputs: [
    InputDecl(
      kind: InputKind.text,
      name: 'path',
      required: false,
      description:
          'Destination path. Omit it in the app to open the export pane.',
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'layout',
      required: false,
      description: 'Tab to plot. Defaults to the current layout.',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'corner1',
      required: false,
      description: 'First corner of a one-shot plot window',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'corner2',
      required: false,
      description: 'Opposite corner of a one-shot plot window',
    ),
    InputDecl(
      kind: InputKind.keyword,
      name: 'format',
      required: false,
      options: ['svg', 'pdf', 'png', 'jpg'],
      description:
          "svg, pdf, png, or jpg. When omitted, a path uses its extension, otherwise svg. Opening the pane keeps the drawing's last choice.",
    ),
    InputDecl(
      kind: InputKind.keyword,
      name: 'scope',
      required: false,
      options: ['extents', 'view', 'window', 'selection'],
      description:
          'extents, view, window, or selection. corner1 and corner2 override this.',
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'layers',
      required: false,
      description:
          'Layer names to include, comma-separated. Omit to plot every printable layer.',
    ),
  ],
);

class PrintExportCommand extends Command {
  const PrintExportCommand(CommandHost host) : super(host: host);

  @override
  CommandSpec get spec => _spec;

  @override
  CommandRisk get risk => CommandRisk.readOnly;

  @override
  Future<CommandResult> execute(DocumentSession session, CommandParams run) =>
      runExport(run, session, shell);
}

Layout? plotLayout(CommandParams run, DocumentSession session) {
  final requested = run.value<String>('layout')?.trim() ?? '';
  if (requested.isEmpty) return session.document.activeLayout;
  return layoutNamed(session.document, requested);
}

(String?, Bounds2?) resolvePlotWindow(
  CommandParams run,
  DocumentSession session,
  Layout layout,
) {
  final first = run.value<Vec2>('corner1');
  final second = run.value<Vec2>('corner2');
  if (first == null && second == null) return (null, layout.plotWindow);
  if (first == null || second == null) {
    return ('Plot window needs both corners.', null);
  }
  final box = Bounds2.fromCorners(first, second);
  if (box.width <= 1e-9 || box.height <= 1e-9) {
    return ('Plot window must have a positive size.', null);
  }
  return (null, box);
}

/// Drawing title with [extension], stripping a known drawing suffix first.
String plotSuggestedName(String title, String extension) {
  var stem = title.trim();
  if (stem.isEmpty) stem = 'Drawing';
  final lower = stem.toLowerCase();
  for (final known in ['dwg', 'dxf', 'svg', 'pdf']) {
    final suffix = '.$known';
    if (lower.endsWith(suffix)) {
      stem = stem.substring(0, stem.length - suffix.length);
      break;
    }
  }
  return '$stem.$extension';
}

/// A scripted [path] is used as-is. An interactive run with no path opens the
/// save dialog. A headless run with no path stops the command.
Future<({String? path, CommandResult? stop})> resolvePlotPath(
  CommandParams run,
  DocumentSession session,
  CommandHost shell, {
  required String extension,
  required String typeLabel,
  required List<String> uniformTypeIdentifiers,
}) async {
  final given = run.value<String>('path')?.trim() ?? '';
  if (given.isNotEmpty) return (path: given, stop: null);
  if (!run.interactive) {
    return (
      path: null,
      stop: const CommandResult.failed('A destination path is required.'),
    );
  }
  try {
    final chosen = await saveFileDialog(
      suggestedName: plotSuggestedName(
        shell.drawingTitle(session),
        extension,
      ),
      extensions: [extension],
      typeLabel: typeLabel,
      uniformTypeIdentifiers: uniformTypeIdentifiers,
    );
    if (chosen == null) {
      return (path: null, stop: const CommandResult.cancelled());
    }
    return (path: chosen, stop: null);
  } catch (error) {
    return (
      path: null,
      stop: CommandResult.failed('The file dialog failed: $error'),
    );
  }
}

String exportedPlotMessage(CommandHost shell, String path) =>
    l10nForLanguage(shell.locale).exported_file(p.basename(path));

/// Names from a comma-separated string. Null when the argument was omitted,
/// which means every printable layer.
Set<String>? exportLayerFilter(CommandParams run) {
  if (!run.has('layers')) return null;
  final text = run.value<String>('layers')?.trim() ?? '';
  if (text.isEmpty) return {};
  return text
      .split(',')
      .map((part) => part.trim())
      .where((part) => part.isNotEmpty)
      .toSet();
}

Set<String> defaultPlotLayers(CadDocument document) {
  final names = <String>{
    for (final layer in document.layers.values)
      if (document.isLayerPlottable(layer.name)) layer.name,
  };
  for (final entity in document.entities) {
    final layer = entity.props.layer;
    if (document.isLayerPlottable(layer)) names.add(layer);
  }
  return names;
}

/// Interactive runs with no path open the export pane. A path writes now.
Future<CommandResult> runExport(
  CommandParams run,
  DocumentSession session,
  CommandHost shell,
) async {
  final given = run.value<String>('path')?.trim() ?? '';
  if (given.isEmpty) {
    if (!run.interactive) {
      final requested = run.value<String>('format')?.trim() ?? '';
      if (ExportFormat.tryParse(requested) == ExportFormat.png) {
        return _readPngResult(run, session, shell);
      }
      return const CommandResult.failed('A destination path is required.');
    }
    final requestedFormat = run.value<String>('format')?.trim() ?? '';
    final requestedScope = run.value<String>('scope')?.trim() ?? '';
    shell.openExport(
      format: requestedFormat.isEmpty ? null : requestedFormat,
      scope: requestedScope.isEmpty ? null : requestedScope,
    );
    return const CommandResult.ok();
  }

  final format = _exportFormat(run, given);
  if (format == null) {
    return const CommandResult.failed('Unknown export format.');
  }
  final layout = plotLayout(run, session);
  if (layout == null) {
    return CommandResult.failed(
      'No layout named ${run.value<String>('layout')}',
    );
  }
  final window = _exportWindow(run, session, shell, layout);
  if (window.$1 != null) return CommandResult.failed(window.$1!);
  return writePlot(
    session,
    shell,
    given,
    layout,
    window: window.$2,
    layers: exportLayerFilter(run),
    format: format,
  );
}

String? _exportFormat(CommandParams run, String path) {
  final requested = run.value<String>('format')?.trim() ?? '';
  if (requested.isNotEmpty) {
    return ExportFormat.tryParse(requested)?.extension;
  }
  final ext = p.extension(path);
  final fromName = ext.startsWith('.') ? ext.substring(1) : ext;
  return ExportFormat.tryParse(fromName)?.extension ?? 'svg';
}

(String?, Bounds2?) _exportWindow(
  CommandParams run,
  DocumentSession session,
  CommandHost shell,
  Layout layout,
) {
  final hasCorners =
      run.value<Vec2>('corner1') != null || run.value<Vec2>('corner2') != null;
  if (hasCorners) return resolvePlotWindow(run, session, layout);
  final requested = run.value<String>('scope')?.trim() ?? '';
  if (requested.isEmpty) return (null, null);
  final scope = ExportScope.tryParse(requested);
  if (scope == null) return ('Unknown export scope.', null);
  return switch (scope) {
    ExportScope.extents || ExportScope.window => (null, null),
    ExportScope.view => _visiblePlotWindow(session, shell),
    ExportScope.selection => _selectionPlotWindow(session),
  };
}

(String?, Bounds2?) _visiblePlotWindow(
  DocumentSession session,
  CommandHost shell,
) {
  final sessionView = shell.describeSession(
    session,
  )['viewport'];
  final described = shell.describeView();
  final box =
      _boundsOf(sessionView is Map ? sessionView['visible'] : null) ??
      _boundsOf(sessionView is Map ? sessionView['frame'] : null) ??
      _boundsOf(described['visible']) ??
      _boundsOf(described['frame']);
  if (box == null) return ('A visible window is not available.', null);
  return (null, box);
}

Bounds2? _boundsOf(Object? visible) {
  if (visible is! List || visible.length < 4) return null;
  final coords = <double>[];
  for (final item in visible.take(4)) {
    if (item is! num) return null;
    coords.add(item.toDouble());
  }
  final box = Bounds2(coords[0], coords[1], coords[2], coords[3]);
  if (box.width <= 1e-9 || box.height <= 1e-9) return null;
  return box;
}

/// Paints [layout] to PNG bytes. Does not write a file.
///
/// [canvas] is the on-screen background. Omit it for a white-paper plot.
Future<Uint8List> readPlotPng({
  required CadDocument document,
  required Layout layout,
  ShxFontTable shxFonts = const ShxFontTable(),
  Bounds2? window,
  Set<String>? layers,
  Color? canvas,
}) {
  final frame = Plotter.frame(document, layout: layout, window: window);
  return renderPlotPng(
    document: document,
    frame: frame,
    layers: layers ?? defaultPlotLayers(document),
    shxFonts: shxFonts,
    canvas: canvas,
    layout: layout,
  );
}

Future<CommandResult> _readPngResult(
  CommandParams run,
  DocumentSession session,
  CommandHost shell,
) async {
  final layout = plotLayout(run, session);
  if (layout == null) {
    return CommandResult.failed(
      'No layout named ${run.value<String>('layout')}',
    );
  }
  final window = _exportWindow(run, session, shell, layout);
  if (window.$1 != null) return CommandResult.failed(window.$1!);
  final argb = shell.canvasColor;
  final png = await readPlotPng(
    document: session.document,
    layout: layout,
    shxFonts: await shell.loadShxFontsFor(session),
    window: window.$2,
    layers: exportLayerFilter(run),
    canvas: argb == null ? null : Color(argb),
  );
  final scope = run.value<String>('scope')?.trim() ?? '';
  return CommandResult.ok(
    data: {
      'bytes': png.length,
      'layout': layout.name,
      if (scope.isNotEmpty) 'scope': scope,
      'image': _pngImageField(png),
    },
  );
}

Map<String, Object?> _pngImageField(Uint8List png) => {
  'mime': 'image/png',
  'data': base64Encode(png),
};

(String?, Bounds2?) _selectionPlotWindow(DocumentSession session) {
  final box = selectionPlotWindow(
    session.document,
    session.selection.ids,
  );
  if (box == null) return ('Nothing is selected.', null);
  return (null, box);
}

Future<CommandResult> writePlot(
  DocumentSession session,
  CommandHost shell,
  String path,
  Layout layout, {
  Bounds2? window,
  Set<String>? layers,
  required String format,
}) async {
  final document = session.document;
  final shxFonts = await shell.loadShxFontsFor(session);
  switch (format) {
    case 'svg':
      final svg = const Plotter().toSvg(
        document,
        layout: layout,
        window: window,
        layers: layers,
        shxFonts: shxFonts,
      );
      await File(path).writeAsString(svg);
      return CommandResult.ok(
        message: exportedPlotMessage(shell, path),
        data: {'path': path, 'bytes': svg.length, 'layout': layout.name},
      );
    case 'pdf':
      final pdf = await const Plotter().toPdf(
        document,
        layout: layout,
        window: window,
        layers: layers,
        shxFonts: shxFonts,
      );
      await File(path).writeAsBytes(pdf);
      return CommandResult.ok(
        message: exportedPlotMessage(shell, path),
        data: {'path': path, 'bytes': pdf.length, 'layout': layout.name},
      );
    case 'png':
    case 'jpg':
      final png = await readPlotPng(
        document: document,
        layout: layout,
        shxFonts: shxFonts,
        window: window,
        layers: layers,
      );
      final bytes = format == 'jpg' ? _encodeJpg(png) : png;
      await File(path).writeAsBytes(bytes);
      return CommandResult.ok(
        message: exportedPlotMessage(shell, path),
        data: {
          'path': path,
          'bytes': bytes.length,
          'layout': layout.name,
          if (format == 'png') 'image': _pngImageField(png),
        },
      );
    default:
      return const CommandResult.failed('Unknown export format.');
  }
}

Uint8List _encodeJpg(Uint8List png) {
  final decoded = img.decodePng(png);
  if (decoded == null) {
    throw StateError('The plot image could not be encoded.');
  }
  return Uint8List.fromList(img.encodeJpg(decoded, quality: 90));
}
