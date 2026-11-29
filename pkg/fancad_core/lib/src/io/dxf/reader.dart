import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import '../../geometry/bounds.dart';
import '../../geometry/vector.dart';
import '../../model/document/block_record.dart';
import '../../model/document/draw_order.dart';
import '../../model/document/drawing_data.dart';
import '../../model/document/layout.dart';
import '../../model/document/paper_viewport.dart';
import '../../model/entity/entity.dart';
import '../../model/entity/hatch_pattern_line.dart';
import '../../model/entity/text_alignment.dart';
import '../../model/style.dart';
import '../acis_sat.dart';
import '../ocs.dart';
import '../text_codepage.dart';

/// Reads ASCII DXF into a [DrawingData].
///
/// The scan is a single pass with a one-pair pushback so repeated group
/// codes (LWPOLYLINE vertices) survive. Entities are registered in bulk and
/// the spatial index is built once at the end, which is what makes a DXF
/// with a hundred thousand entities open in seconds rather than minutes.
class DxfReader {
  const DxfReader();

  Future<DrawingData> readFile(String path) async {
    return readString(_decodeFile(await File(path).readAsBytes()));
  }

  /// Decodes a DXF file using its declared version and codepage.
  ///
  /// R2007+ DXF is UTF-8 by specification. Older files are encoded with
  /// `$DWGCODEPAGE`; a file that declares neither is probed as UTF-8, then
  /// GBK, then Latin-1.
  static String _decodeFile(Uint8List bytes) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xef &&
        bytes[1] == 0xbb &&
        bytes[2] == 0xbf) {
      return utf8.decode(bytes.sublist(3));
    }
    final version = _headerValue(bytes, r'$ACADVER');
    if (version != null && _isUtf8Version(version)) {
      try {
        return utf8.decode(bytes);
      } on FormatException {
        // A mislabelled legacy file: fall through to its codepage.
      }
    }
    final codePage = _headerValue(bytes, r'$DWGCODEPAGE');
    if (codePage != null) {
      return decodeTextCodepage(bytes, _codepageOf(codePage));
    }
    return decodeTextCodepageAuto(bytes);
  }

  static bool _isUtf8Version(String version) => switch (version.trim()) {
    'AC1021' || 'AC1024' || 'AC1027' || 'AC1032' => true,
    _ => false,
  };

  static int _codepageOf(String value) {
    final normalized = value.trim().toUpperCase().replaceAll('-', '_');
    return switch (normalized) {
      'ANSI_936' || 'CP936' || 'GBK' || 'GB2312' => 39,
      _ => 0,
    };
  }

  /// Reads an ASCII header value that follows its `9/$NAME` marker.
  static String? _headerValue(Uint8List bytes, String name) {
    final marker = _indexOfAscii(bytes, name);
    if (marker < 0) return null;
    final markerLineEnd = _indexOfByte(bytes, 0x0a, marker);
    if (markerLineEnd < 0) return null;
    final valueLineEnd = _indexOfByte(bytes, 0x0a, markerLineEnd + 1);
    if (valueLineEnd < 0) return null;
    var end = _indexOfByte(bytes, 0x0a, valueLineEnd + 1);
    if (end < 0) end = bytes.length;
    final value = latin1
        .decode(Uint8List.sublistView(bytes, valueLineEnd + 1, end))
        .trim();
    return value.isEmpty ? null : value;
  }

  static int _indexOfAscii(Uint8List data, String needle) {
    if (needle.isEmpty) return 0;
    final first = needle.codeUnitAt(0);
    final limit = data.length - needle.length;
    outer:
    for (var i = 0; i <= limit; i++) {
      if (data[i] != first) continue;
      for (var j = 1; j < needle.length; j++) {
        if (data[i + j] != needle.codeUnitAt(j)) continue outer;
      }
      return i;
    }
    return -1;
  }

  static int _indexOfByte(Uint8List data, int byte, int start) {
    for (var i = start; i < data.length; i++) {
      if (data[i] == byte) return i;
    }
    return -1;
  }

  DrawingData readString(String text) {
    final scan = _Scan(text);
    final document = DrawingData();
    final blockEntities = <String, List<int>>{};
    final blockDefs = <String, Map<int, String>>{};
    final viewportsByBlock = <String, List<PaperViewport>>{};
    final layoutRecords = <Map<int, String>>[];
    final blockHandles = <String, String>{};
    final sortTables = <_SortTable>[];
    final handleToId = <String, int>{};
    final idToHandle = <int, String>{};
    String section = '';
    String? currentBlock;
    var nextId = 1;

    void addEntity(CadEntity entity, String? handle) {
      if (handle != null) {
        handleToId[handle] = entity.id;
        idToHandle[entity.id] = handle;
      }
      document.registerImportedEntity(entity);
      final owner = currentBlock ?? document.modelSpaceBlockName;
      blockEntities.putIfAbsent(owner, () => []).add(entity.id);
    }

    while (true) {
      final pair = scan.next();
      if (pair == null) break;
      if (pair.code != 0) continue;
      final type = pair.value;
      if (type == 'SECTION') {
        final name = scan.next();
        section = name?.code == 2 ? name!.value : '';
        if (section == 'HEADER') {
          _readHeader(document, scan);
          section = '';
        }
        continue;
      }
      if (type == 'ENDSEC' || type == 'EOF') {
        section = '';
        continue;
      }
      if (type == 'LTYPE' && section == 'TABLES') {
        final lineType = _lineType(scan.collectPairs());
        if (lineType != null) document.putLineType(lineType);
        continue;
      }
      if (type == 'LAYER' && section == 'TABLES') {
        document.putLayer(_layer(scan.collectMap()));
        continue;
      }
      if (type == 'STYLE' && section == 'TABLES') {
        final style = _textStyle(scan.collectMap());
        if (style != null) document.putTextStyle(style);
        continue;
      }
      if (type == 'DIMSTYLE' && section == 'TABLES') {
        document.putDimStyle(_dimStyle(scan.collectMap()));
        continue;
      }
      if (type == 'BLOCK_RECORD' && section == 'TABLES') {
        final values = scan.collectMap();
        final name = values[2];
        final handle = values[5];
        if (name != null && name.isNotEmpty && handle != null) {
          blockHandles[handle.toUpperCase()] = name;
        }
        continue;
      }
      if (type == 'BLOCK') {
        final values = scan.collectMap();
        currentBlock = values[2] ?? document.modelSpaceBlockName;
        blockEntities.putIfAbsent(currentBlock, () => []);
        blockDefs[currentBlock] = values;
        continue;
      }
      if (type == 'ENDBLK') {
        currentBlock = null;
        continue;
      }
      if (type == 'LAYOUT' && section == 'OBJECTS') {
        layoutRecords.add(scan.collectMap());
        continue;
      }
      if (type == 'SORTENTSTABLE' && section == 'OBJECTS') {
        final table = _sortTable(scan.collectPairs());
        if (table != null) sortTables.add(table);
        continue;
      }
      if (type == 'VIEWPORT' &&
          (section == 'ENTITIES' || section == 'BLOCKS')) {
        final viewport = _decodeViewport(scan.collectPairs());
        if (viewport != null) {
          final owner = currentBlock ?? document.modelSpaceBlockName;
          viewportsByBlock.putIfAbsent(owner, () => []).add(viewport);
        }
        continue;
      }
      if (section == 'ENTITIES' || section == 'BLOCKS') {
        if (type == 'POLYLINE') {
          final id = nextId++;
          final (entity, handle) = _readPolyline(scan, id);
          if (entity != null) addEntity(entity, handle);
          continue;
        }
        final id = nextId++;
        final pairs = scan.collectPairs();
        var entity = _decode(type, pairs, id);
        if (entity is InsertEntity) {
          final attributes = _readAttributes(scan);
          if (attributes.isNotEmpty) {
            entity = entity.withAttributes({
              ...entity.attributes,
              ...attributes,
            });
          }
        }
        if (entity != null) addEntity(entity, _handleInPairs(pairs));
      }
    }

    if (blockEntities.isEmpty && document.entities.isNotEmpty) {
      blockEntities[document.modelSpaceBlockName] = [
        for (final entity in document.entities) entity.id,
      ];
    }
    _applySortTables(
      blockEntities,
      sortTables,
      blockHandles,
      handleToId,
      idToHandle,
    );
    for (final entry in blockEntities.entries) {
      final values = blockDefs[entry.key] ?? const {};
      final path = values[1] ?? '';
      document.putBlock(
        BlockRecord(
          name: entry.key,
          basePoint: Vec2(
            double.tryParse(values[10] ?? '0') ?? 0,
            double.tryParse(values[20] ?? '0') ?? 0,
          ),
          entityIds: entry.value,
          isLayoutBlock:
              entry.key.toUpperCase().contains('MODEL_SPACE') ||
              entry.key.toUpperCase().contains('PAPER_SPACE') ||
              entry.key == document.modelSpaceBlockName,
          isAnonymous: entry.key.startsWith('*'),
          xrefPath: path,
          description: path.isEmpty ? '' : 'Xref $path',
        ),
      );
    }
    _applyLayouts(document, layoutRecords, viewportsByBlock, blockHandles);
    return document;
  }

  static String? _handleInPairs(List<(int, String)> pairs) {
    for (final (code, value) in pairs) {
      if (code == 5) return _normalizeHandle(value);
    }
    return null;
  }

  static String? _handleInMap(Map<int, String> values) =>
      _normalizeHandle(values[5]);

  static String? _normalizeHandle(String? value) {
    final text = value?.trim().toUpperCase() ?? '';
    return text.isEmpty ? null : text;
  }

  /// Reads one `SORTENTSTABLE` object.
  ///
  /// The object first lists reactor handles, then its owner block record, then
  /// pairs of `331` entity handle and `5` sort handle. The last `330` is the
  /// owner; any earlier one belongs to the reactor group.
  static _SortTable? _sortTable(List<(int, String)> pairs) {
    String? owner;
    final entries = <(String, String)>[];
    for (var i = 0; i < pairs.length; i++) {
      final (code, value) = pairs[i];
      if (code == 330) {
        owner = _normalizeHandle(value);
        continue;
      }
      if (code != 331) continue;
      final entity = _normalizeHandle(value);
      if (entity == null) continue;
      if (i + 1 >= pairs.length || pairs[i + 1].$1 != 5) continue;
      final sort = _normalizeHandle(pairs[i + 1].$2);
      i++;
      if (sort == null) continue;
      entries.add((entity, sort));
    }
    if (owner == null || entries.isEmpty) return null;
    return _SortTable(owner: owner, entries: entries);
  }

  /// Folds each sort table into the owning block's entity list.
  ///
  /// An entity the table does not name keeps its own handle as the sort key,
  /// which is AutoCAD's default. Baked here, the order survives every later
  /// consumer, including a save.
  static void _applySortTables(
    Map<String, List<int>> blockEntities,
    List<_SortTable> tables,
    Map<String, String> blockHandles,
    Map<String, int> handleToId,
    Map<int, String> idToHandle,
  ) {
    for (final table in tables) {
      final resolved = blockHandles[table.owner];
      if (resolved == null) continue;
      // The ENTITIES section files model entities under the document's default
      // model block name, while the table owner resolves through the file's
      // BLOCK_RECORD spelling. Match without case so both land on one list.
      final blockName = blockEntities.keys.firstWhere(
        (name) => name.toUpperCase() == resolved.toUpperCase(),
        orElse: () => '',
      );
      if (blockName.isEmpty) continue;
      final ids = blockEntities[blockName];
      if (ids == null || ids.length < 2) continue;
      final keys = <int, int>{};
      for (final (entityHandle, sortHandle) in table.entries) {
        final id = handleToId[entityHandle];
        final key = int.tryParse(sortHandle, radix: 16);
        if (id == null || key == null) continue;
        keys[id] = key;
      }
      if (keys.isEmpty) continue;
      int naturalKey(int id) {
        final handle = idToHandle[id];
        if (handle == null) return id;
        return int.tryParse(handle, radix: 16) ?? id;
      }

      blockEntities[blockName] = orderByDrawOrder(
        ids,
        keys,
        naturalKey: naturalKey,
      );
    }
  }

  static void _applyLayouts(
    DrawingData document,
    List<Map<int, String>> records,
    Map<String, List<PaperViewport>> viewportsByBlock,
    Map<String, String> blockHandles,
  ) {
    if (records.isNotEmpty) {
      for (final values in records) {
        final name = values[1] ?? 'Layout';
        final owned = values[330]?.toUpperCase();
        final blockName =
            values[2] ??
            (owned != null ? blockHandles[owned] : null) ??
            document.modelSpaceBlockName;
        final isModel =
            name.toLowerCase() == 'model' ||
            blockName == document.modelSpaceBlockName;
        document.addLayout(
          Layout(
            name: name,
            blockName: blockName,
            isModelSpace: isModel,
            tabOrder: int.tryParse(values[71] ?? '0') ?? 0,
            paperWidth: double.tryParse(values[44] ?? '297') ?? 297,
            paperHeight: double.tryParse(values[45] ?? '210') ?? 210,
            plotRotation:
                (int.tryParse(values[75] ?? '0') ?? 0).clamp(0, 3) * 90,
            plotWindow: _plotWindow(values),
            plotScale: double.tryParse(values[142] ?? '') ?? 1,
            plotFit: (int.tryParse(values[290] ?? '0') ?? 0) != 0,
            plotOffsetX: double.tryParse(values[46] ?? '') ?? 0,
            plotOffsetY: double.tryParse(values[47] ?? '') ?? 0,
            viewports: viewportsByBlock[blockName] ?? const [],
          ),
        );
      }
      return;
    }

    var tab = 1;
    for (final block in document.blocks.values) {
      if (!block.isLayoutBlock) continue;
      if (block.name == document.modelSpaceBlockName) continue;
      if (!block.name.toUpperCase().contains('PAPER_SPACE')) continue;
      document.addLayout(
        Layout(
          name: 'Layout$tab',
          blockName: block.name,
          tabOrder: tab,
          viewports: viewportsByBlock[block.name] ?? const [],
        ),
      );
      tab++;
    }
  }

  static int _transparencyFromDxf(String? raw) {
    final value = int.tryParse(raw ?? '');
    if (value == null) return -1;
    // 0x020000TT: TT is 0 (transparent) to 255 (opaque).
    final alpha = value & 0xff;
    if (alpha >= 255) return -1;
    return ((255 - alpha) * 100 / 255).clamp(0, 90).round();
  }

  static Bounds2? _plotWindow(Map<int, String> values) {
    if ((int.tryParse(values[72] ?? '') ?? -1) != 4) return null;
    final minX = double.tryParse(values[48] ?? '');
    final minY = double.tryParse(values[49] ?? '');
    final maxX = double.tryParse(values[140] ?? '');
    final maxY = double.tryParse(values[141] ?? '');
    if (minX == null || minY == null || maxX == null || maxY == null) {
      return null;
    }
    return Bounds2.fromCorners(Vec2(minX, minY), Vec2(maxX, maxY));
  }

  static PaperViewport? _decodeViewport(List<(int, String)> pairs) {
    final values = <int, String>{};
    final frozen = <String>[];
    for (final (code, value) in pairs) {
      values[code] = value;
      if (code == 331) {
        final name = value.trim();
        if (name.isNotEmpty) frozen.add(name);
      }
    }
    double n(int code, [double fallback = 0]) =>
        double.tryParse(values[code] ?? '') ?? fallback;
    final id = int.tryParse(values[69] ?? '0') ?? 0;
    if (id == 1) return null;
    final width = n(40);
    final height = n(41);
    if (width <= 0 || height <= 0) return null;
    final cx = n(10);
    final cy = n(20);
    final viewHeight = n(45);
    final flags = int.tryParse(values[90] ?? '0') ?? 0;
    final onOff = int.tryParse(values[68] ?? '1') ?? 1;
    return PaperViewport(
      paperBounds: Bounds2(
        cx - width / 2,
        cy - height / 2,
        cx + width / 2,
        cy + height / 2,
      ),
      modelCenter: Vec2(n(12), n(22)),
      scale: viewHeight > 0 ? height / viewHeight : 1,
      rotation: n(50) * math.pi / 180,
      isOn: onOff > 0 && flags & 131072 == 0,
      locked: flags & 16384 != 0,
      layer: values[8] ?? '0',
      frozenLayers: frozen,
    );
  }

  static void _readHeader(DrawingData document, _Scan scan) {
    String? name;
    while (true) {
      final pair = scan.next();
      if (pair == null) return;
      if (pair.code == 0) {
        scan.push(pair);
        return;
      }
      if (pair.code == 9) {
        name = pair.value;
        continue;
      }
      if (name == r'$CLAYER' && pair.code == 8) {
        document.currentLayer = pair.value;
      } else if (name == r'$DIMSTYLE' && (pair.code == 2 || pair.code == 7)) {
        document.currentDimStyle = pair.value;
      } else if (name == r'$TEXTSTYLE' && (pair.code == 2 || pair.code == 7)) {
        document.currentTextStyle = pair.value;
      } else if (name != null && name.startsWith(r'$')) {
        document.setHeaderVariable(name, pair.value);
      }
    }
  }

  static TextStyleDef? _textStyle(Map<int, String> v) {
    final name = v[2] ?? '';
    if (name.isEmpty) return null;
    final generation = int.tryParse(v[71] ?? v[70] ?? '0') ?? 0;
    return TextStyleDef(
      name: name,
      fontFamily: (v[3] == null || v[3]!.isEmpty) ? 'txt' : v[3]!,
      bigFontFamily: v[4] ?? '',
      height: double.tryParse(v[40] ?? '') ?? 0,
      widthFactor: double.tryParse(v[41] ?? '') ?? 1,
      obliqueAngle: (double.tryParse(v[50] ?? '') ?? 0) * math.pi / 180,
      backwards: generation & 2 != 0,
      upsideDown: generation & 4 != 0,
    );
  }

  static DimStyleDef _dimStyle(Map<int, String> v) {
    double n(int code, double fallback) =>
        double.tryParse(v[code] ?? '') ?? fallback;
    return DimStyleDef(
      name: v[2] ?? 'Standard',
      textHeight: n(140, 2.5),
      arrowSize: n(41, 2.5),
      extensionLineOffset: n(42, 0.625),
      extensionLineExtend: n(44, 1.25),
      textGap: n(46, 0.625),
      scale: n(40, 1),
      decimalPlaces: int.tryParse(v[271] ?? '') ?? 2,
      textStyle: v[7] ?? 'Standard',
    );
  }

  static LineTypeDef? _lineType(List<(int, String)> pairs) {
    var name = '';
    var description = '';
    var patternLength = 0.0;
    final pattern = <double>[];
    for (final (code, value) in pairs) {
      switch (code) {
        case 2:
          name = value;
        case 3:
          description = value;
        case 40:
          patternLength = double.tryParse(value) ?? 0;
        case 49:
          pattern.add(double.tryParse(value) ?? 0);
      }
    }
    if (name.isEmpty) return null;
    if (patternLength <= 0 && pattern.isNotEmpty) {
      patternLength = pattern.fold<double>(0, (sum, dash) => sum + dash.abs());
    }
    return LineTypeDef(
      name: name,
      description: description,
      pattern: pattern,
      patternLength: patternLength,
    );
  }

  static LayerDef _layer(Map<int, String> v) {
    final flags = int.tryParse(v[70] ?? '0') ?? 0;
    final raw = int.tryParse(v[62] ?? '7') ?? 7;
    final rgb = int.tryParse(v[420] ?? '');
    return LayerDef(
      name: v[2] ?? '0',
      color: rgb != null
          ? CadColor.rgb(rgb)
          : CadColor.indexed(raw.abs() == 0 ? 7 : raw.abs()),
      lineType: v[6] ?? 'Continuous',
      lineWeight: int.tryParse(v[370] ?? '') ?? LineWeight.byDefault,
      visible: raw >= 0,
      frozen: flags & 1 != 0,
      locked: flags & 4 != 0,
      plottable: (int.tryParse(v[290] ?? '1') ?? 1) != 0,
      transparency: _transparencyFromDxf(v[440]),
    );
  }

  static Vec3 _extrusion(Map<int, String> v) {
    if (!v.containsKey(210) && !v.containsKey(220) && !v.containsKey(230)) {
      return const Vec3(0, 0, 1);
    }
    return Vec3(
      double.tryParse(v[210] ?? '0') ?? 0,
      double.tryParse(v[220] ?? '0') ?? 0,
      double.tryParse(v[230] ?? '1') ?? 1,
    );
  }

  static HatchEntity? _hatch(
    int id,
    EntityProps props,
    List<(int, String)> pairs,
    Map<int, String> v,
  ) {
    final loops = <HatchLoop>[];
    var isOuter = true;
    var remaining = 0;
    final xs = <double>[];
    final ys = <double>[];

    void flush() {
      if (xs.length < 3) {
        xs.clear();
        ys.clear();
        remaining = 0;
        return;
      }
      final vertices = Float64List(xs.length * 2);
      for (var i = 0; i < xs.length; i++) {
        vertices[i * 2] = xs[i];
        vertices[i * 2 + 1] = i < ys.length ? ys[i] : 0;
      }
      loops.add(HatchLoop(vertices: vertices, isOuter: isOuter));
      xs.clear();
      ys.clear();
      remaining = 0;
    }

    for (final (code, value) in pairs) {
      if (code == 92) {
        isOuter = (int.tryParse(value) ?? 0) != 0;
      } else if (code == 93) {
        if (xs.isNotEmpty) flush();
        remaining = int.tryParse(value) ?? 0;
      } else if (code == 10 && remaining > 0) {
        xs.add(double.tryParse(value) ?? 0);
        ys.add(0);
      } else if (code == 20 && ys.isNotEmpty && remaining > 0) {
        ys[ys.length - 1] = double.tryParse(value) ?? 0;
        if (xs.length >= remaining) flush();
      }
    }
    if (xs.length >= 3) flush();
    if (loops.isEmpty) return null;
    double n(int code, [double fallback = 0]) =>
        double.tryParse(v[code] ?? '') ?? fallback;
    return HatchEntity(
      id: id,
      props: props,
      loops: loops,
      patternName: v[2] ?? 'SOLID',
      solid: (int.tryParse(v[70] ?? '0') ?? 0) != 0,
      patternScale: n(41, 1) <= 0 ? 1 : n(41, 1),
      patternAngle: n(52) * math.pi / 180,
      patternLines: _patternLines(pairs),
    );
  }

  /// The resolved definition lines that follow group 78, which is what a DXF
  /// writer puts on the entity once the pattern has been rotated and scaled.
  static List<HatchPatternLine> _patternLines(List<(int, String)> pairs) {
    final lines = <HatchPatternLine>[];
    var reading = false;
    double angle = 0;
    double originX = 0;
    double originY = 0;
    double deltaX = 0;
    double deltaY = 0;
    final dashes = <double>[];
    var started = false;

    void flush() {
      if (!started) return;
      lines.add(
        HatchPatternLine(
          angle: angle,
          originX: originX,
          originY: originY,
          deltaX: deltaX,
          deltaY: deltaY,
          dashes: List<double>.of(dashes),
        ),
      );
      dashes.clear();
      started = false;
    }

    for (final (code, value) in pairs) {
      final number = double.tryParse(value) ?? 0;
      if (code == 78) {
        reading = true;
        continue;
      }
      if (!reading) continue;
      switch (code) {
        case 53:
          flush();
          started = true;
          angle = number * math.pi / 180;
          originX = 0;
          originY = 0;
          deltaX = 0;
          deltaY = 0;
        case 43:
          originX = number;
        case 44:
          originY = number;
        case 45:
          deltaX = number;
        case 46:
          deltaY = number;
        case 49:
          dashes.add(number);
      }
    }
    flush();
    return lines;
  }

  static CadEntity? _decode(String type, List<(int, String)> pairs, int id) {
    final entity = _decodeInOcs(type, pairs, id);
    if (entity == null) return null;
    // 3DFACE shares SolidEntity with SOLID but its corners are WCS.
    if (type == '3DFACE') return entity;
    return bakeOcs(entity, _extrusion({for (final (c, v) in pairs) c: v}));
  }

  /// Consumes the ATTRIB records that follow an INSERT, up to SEQEND.
  ///
  /// Old-style polyline VERTEX records and INSERT attributes are sub-records,
  /// not independent entities. Folding them into their owner here keeps the
  /// main scan a single group-0 dispatch loop.
  static Map<String, String> _readAttributes(_Scan scan) {
    final attributes = <String, String>{};
    while (true) {
      final pair = scan.next();
      if (pair == null) break;
      if (pair.code != 0) {
        scan.push(pair);
        break;
      }
      if (pair.value == 'ATTRIB') {
        final values = scan.collectMap();
        final tag = values[2];
        if (tag != null && tag.isNotEmpty) {
          attributes[tag] = values[1] ?? '';
        }
        continue;
      }
      if (pair.value == 'SEQEND') {
        scan.collectPairs();
        break;
      }
      scan.push(pair);
      break;
    }
    return attributes;
  }

  /// Reads an old-style POLYLINE and its VERTEX records.
  ///
  /// LWPOLYLINE stores vertices inline; R12 and earlier use a header record
  /// followed by VERTEX entities and a SEQEND. Polyface meshes store face
  /// indices rather than coordinates and have no model counterpart, so they
  /// are consumed but not turned into a polyline.
  static (CadEntity?, String?) _readPolyline(_Scan scan, int id) {
    final values = scan.collectMap();
    final handle = _handleInMap(values);
    final props = _propsOf(values);
    final flags = int.tryParse(values[70] ?? '0') ?? 0;
    final mesh = (flags & (16 | 64)) != 0;
    final buffer = <double>[];
    while (true) {
      final pair = scan.next();
      if (pair == null) break;
      if (pair.code != 0) {
        scan.push(pair);
        break;
      }
      if (pair.value == 'VERTEX') {
        final vertex = scan.collectMap();
        if (!mesh) {
          buffer
            ..add(double.tryParse(vertex[10] ?? '') ?? 0)
            ..add(double.tryParse(vertex[20] ?? '') ?? 0)
            ..add(double.tryParse(vertex[42] ?? '') ?? 0);
        }
        continue;
      }
      if (pair.value == 'SEQEND') {
        scan.collectPairs();
        break;
      }
      scan.push(pair);
      break;
    }
    if (buffer.isEmpty) return (null, handle);
    final polyline = PolylineEntity(
      id: id,
      props: props,
      vertices: Float64List.fromList(buffer),
      closed: flags & 1 != 0,
      constantWidth: double.tryParse(values[43] ?? '') ?? 0,
    );
    return (bakeOcs(polyline, _extrusion(values)), handle);
  }

  /// The common attributes shared by every decoded entity.
  static EntityProps _propsOf(Map<int, String> v) => EntityProps(
    layer: v[8] ?? '0',
    color: v.containsKey(420)
        ? CadColor.rgb(int.tryParse(v[420]!) ?? 0)
        : v.containsKey(62)
        ? CadColor.indexed(int.tryParse(v[62]!) ?? 256)
        : const CadColor.byLayer(),
    lineType: v[6] ?? 'ByLayer',
    lineWeight: v.containsKey(370)
        ? int.tryParse(v[370]!) ?? LineWeight.byLayer
        : LineWeight.byLayer,
    lineTypeScale: v.containsKey(48) ? double.tryParse(v[48]!) ?? 1 : 1,
    transparency: _transparencyFromDxf(v[440]),
    visible: (int.tryParse(v[60] ?? '0') ?? 0) == 0,
  );

  /// The entity as the file wrote it, still in its OCS.
  static CadEntity? _decodeInOcs(
    String type,
    List<(int, String)> pairs,
    int id,
  ) {
    final v = <int, String>{};
    final xs = <double>[];
    final ys = <double>[];
    final bulges = <double>[];
    for (final (code, value) in pairs) {
      v[code] = value;
      if (code == 10) {
        xs.add(double.tryParse(value) ?? 0);
        ys.add(0);
        bulges.add(0);
      } else if (code == 20 && ys.isNotEmpty) {
        ys[ys.length - 1] = double.tryParse(value) ?? 0;
      } else if (code == 42 && bulges.isNotEmpty) {
        bulges[bulges.length - 1] = double.tryParse(value) ?? 0;
      }
    }

    final props = _propsOf(v);
    double n(int code, [double fallback = 0]) =>
        double.tryParse(v[code] ?? '') ?? fallback;
    Vec2 xy(int xCode, int yCode) => Vec2(n(xCode), n(yCode));

    switch (type) {
      case 'LINE':
        return LineEntity(
          id: id,
          props: props,
          start: Vec2(n(10), n(20)),
          end: Vec2(n(11), n(21)),
        );
      case 'CIRCLE':
        return CircleEntity(
          id: id,
          props: props,
          center: xy(10, 20),
          radius: n(40),
        );
      case 'ARC':
        return ArcEntity(
          id: id,
          props: props,
          center: xy(10, 20),
          radius: n(40),
          startAngle: n(50) * math.pi / 180,
          endAngle: n(51) * math.pi / 180,
        );
      case 'POINT':
        return PointEntity(id: id, props: props, position: Vec2(n(10), n(20)));
      case 'LWPOLYLINE':
        if (xs.isEmpty) return null;
        final vertices = Float64List(xs.length * 3);
        for (var i = 0; i < xs.length; i++) {
          vertices[i * 3] = xs[i];
          vertices[i * 3 + 1] = i < ys.length ? ys[i] : 0;
          vertices[i * 3 + 2] = i < bulges.length ? bulges[i] : 0.0;
        }
        return PolylineEntity(
          id: id,
          props: props,
          vertices: vertices,
          closed: (int.tryParse(v[70] ?? '0') ?? 0) & 1 != 0,
          constantWidth: n(43),
        );
      case 'TEXT':
        final hAlign = int.tryParse(v[72] ?? '0') ?? 0;
        final vAlign = int.tryParse(v[73] ?? '0') ?? 0;
        final justified = hAlign != 0 || vAlign != 0;
        return TextEntity(
          id: id,
          props: props,
          position: Vec2(
            justified ? n(11, n(10)) : n(10),
            justified ? n(21, n(20)) : n(20),
          ),
          content: v[1] ?? '',
          height: n(40, 2.5),
          rotation: n(50) * math.pi / 180,
          styleName: v[7] ?? 'Standard',
          widthFactor: n(41, 1) == 0 ? 1 : n(41, 1),
          obliqueAngle: n(51) * math.pi / 180,
          hAlign: hAlign >= 0 && hAlign < TextHAlign.values.length
              ? TextHAlign.values[hAlign]
              : TextHAlign.left,
          vAlign: vAlign >= 0 && vAlign < TextVAlign.values.length
              ? TextVAlign.values[vAlign]
              : TextVAlign.baseline,
        );
      case 'HATCH':
        return _hatch(id, props, pairs, v);
      case 'REGION':
        final sat = StringBuffer();
        for (final (code, value) in pairs) {
          if (code == 1 || code == 3) sat.writeln(value);
        }
        final text = sat.toString();
        final geometry = const AcisSatReader().read(text);
        if (geometry == null) return null;
        final approximated = pairs.any(
          (pair) => pair.$1 == 999 && pair.$2 == 'FanCAD REGION APPROXIMATED',
        );
        return RegionEntity(
          id: id,
          props: props,
          components: geometry.components,
          approximated: approximated || geometry.approximated,
          source: AcisPayload(
            format: 'sat',
            bytes: Uint8List.fromList(utf8.encode(text)),
          ),
        );
      case 'MTEXT':
        return MTextEntity(
          id: id,
          props: props,
          position: xy(10, 20),
          content: v[1] ?? '',
          height: n(40, 2.5),
          rectangleWidth: n(41),
          attachment: int.tryParse(v[71] ?? '1') ?? 1,
          styleName: v[7] ?? 'Standard',
        );
      case 'ATTDEF':
        final flags = int.tryParse(v[70] ?? '0') ?? 0;
        final attdefH = int.tryParse(v[72] ?? '0') ?? 0;
        final attdefV = int.tryParse(v[74] ?? '0') ?? 0;
        final attdefJustified = attdefH != 0 || attdefV != 0;
        return AttdefEntity(
          id: id,
          props: props,
          position: Vec2(
            attdefJustified ? n(11, n(10)) : n(10),
            attdefJustified ? n(21, n(20)) : n(20),
          ),
          defaultValue: v[1] ?? '',
          tag: v[2] ?? '',
          prompt: v[3] ?? '',
          height: n(40, 2.5),
          rotation: n(50) * math.pi / 180,
          styleName: v[7] ?? 'Standard',
          widthFactor: n(41, 1) == 0 ? 1 : n(41, 1),
          obliqueAngle: n(51) * math.pi / 180,
          hAlign: attdefH >= 0 && attdefH < TextHAlign.values.length
              ? TextHAlign.values[attdefH]
              : TextHAlign.left,
          vAlign: attdefV >= 0 && attdefV < TextVAlign.values.length
              ? TextVAlign.values[attdefV]
              : TextVAlign.baseline,
          invisible: flags & 1 != 0,
          constant: flags & 2 != 0,
          verify: flags & 4 != 0,
          preset: flags & 8 != 0,
        );
      case 'ATTRIB':
        final attribH = int.tryParse(v[72] ?? '0') ?? 0;
        final attribV = int.tryParse(v[74] ?? '0') ?? 0;
        final attribJustified = attribH != 0 || attribV != 0;
        return AttribEntity(
          id: id,
          props: props,
          position: Vec2(
            attribJustified ? n(11, n(10)) : n(10),
            attribJustified ? n(21, n(20)) : n(20),
          ),
          value: v[1] ?? '',
          tag: v[2] ?? '',
          height: n(40, 2.5),
          rotation: n(50) * math.pi / 180,
          styleName: v[7] ?? 'Standard',
          widthFactor: n(41, 1) == 0 ? 1 : n(41, 1),
          obliqueAngle: n(51) * math.pi / 180,
          hAlign: attribH >= 0 && attribH < TextHAlign.values.length
              ? TextHAlign.values[attribH]
              : TextHAlign.left,
          vAlign: attribV >= 0 && attribV < TextVAlign.values.length
              ? TextVAlign.values[attribV]
              : TextVAlign.baseline,
          invisible: (int.tryParse(v[70] ?? '0') ?? 0) & 1 != 0,
        );
      case 'INSERT':
      case 'MINSERT':
        return InsertEntity(
          id: id,
          props: props,
          blockName: v[2] ?? '',
          position: xy(10, 20),
          scale: Vec2(n(41, 1), n(42, 1)),
          rotation: n(50) * math.pi / 180,
          columnCount: type == 'MINSERT' ? int.tryParse(v[70] ?? '1') ?? 1 : 1,
          rowCount: type == 'MINSERT' ? int.tryParse(v[71] ?? '1') ?? 1 : 1,
          columnSpacing: type == 'MINSERT' ? n(44) : 0,
          rowSpacing: type == 'MINSERT' ? n(45) : 0,
        );
      case 'ELLIPSE':
        return EllipseEntity(
          id: id,
          props: props,
          center: Vec2(n(10), n(20)),
          majorAxis: Vec2(n(11), n(21)),
          ratio: n(40, 1),
          startParam: n(41),
          endParam: n(42, math.pi * 2),
        );
      case 'SOLID':
      case '3DFACE':
        return SolidEntity(
          id: id,
          props: props,
          corners: [xy(10, 20), xy(11, 21), xy(12, 22), xy(13, 23)],
        );
      case 'RAY':
        return RayEntity(
          id: id,
          props: props,
          origin: Vec2(n(10), n(20)),
          direction: Vec2(n(11, 1), n(21)),
        );
      case 'XLINE':
        return XLineEntity(
          id: id,
          props: props,
          origin: Vec2(n(10), n(20)),
          direction: Vec2(n(11, 1), n(21)),
        );
      case 'DIMENSION':
        final dimensionType = int.tryParse(v[70] ?? '0') ?? 0;
        final family = dimensionType & 0x0F;
        Vec2? groupPoint(int code) =>
            (v.containsKey(code) || v.containsKey(code + 10))
            ? Vec2(n(code), n(code + 10))
            : null;
        final p10 = groupPoint(10);
        final p13 = groupPoint(13);
        final p14 = groupPoint(14);
        final p15 = groupPoint(15);
        final points = <Vec2>[];
        void add(Vec2? point) {
          if (point != null) points.add(point);
        }
        switch (family) {
          case 2:
            // xline1 start/end, xline2 start, arc definition point.
            add(p13);
            add(p14);
            add(p15);
            add(p10);
          case 5:
            // DWG order: arc point, xline1, xline2, angle vertex.
            add(p10);
            add(p13);
            add(p14);
            add(p15);
          case 3 || 4:
            // Diameter/radius: centre and definition point on the circle.
            add(p15);
            add(p10);
          default:
            // Linear, aligned and ordinate: first origin, second origin,
            // dimension line definition point.
            add(p13);
            add(p14);
            add(p10);
        }
        return DimensionEntity(
          id: id,
          props: props,
          blockName: v[2] ?? '',
          textPosition: v.containsKey(11)
              ? Vec2(n(11), n(21))
              : (p10 ?? Vec2.zero()),
          definitionPoints: points,
          measurement: n(42),
          overrideText: v[1] ?? '',
          styleName: v[3] ?? 'Standard',
          dimensionType: dimensionType,
        );
      case 'SPLINE':
        return _spline(id, props, pairs, v);
      case 'LEADER':
        if (xs.isEmpty) return null;
        final vertices = Float64List(xs.length * 2);
        for (var i = 0; i < xs.length; i++) {
          vertices[i * 2] = xs[i];
          vertices[i * 2 + 1] = i < ys.length ? ys[i] : 0;
        }
        return LeaderEntity(
          id: id,
          props: props,
          vertices: vertices,
          hasArrowHead: (int.tryParse(v[71] ?? '1') ?? 1) != 0,
          styleName: v[3] ?? 'Standard',
        );
      case 'MULTILEADER':
        if (xs.isEmpty) return null;
        final vertices = Float64List(xs.length * 2);
        for (var i = 0; i < xs.length; i++) {
          vertices[i * 2] = xs[i];
          vertices[i * 2 + 1] = i < ys.length ? ys[i] : 0;
        }
        return MLeaderEntity(
          id: id,
          props: props,
          vertices: vertices,
          hasArrowHead: (int.tryParse(v[71] ?? '1') ?? 1) != 0,
          content: v[1] ?? '',
          textPosition: Vec2(
            n(11, vertices[vertices.length - 2]),
            n(21, vertices.last),
          ),
          textHeight: n(40, 2.5) <= 0 ? 2.5 : n(40, 2.5),
          textRotation: n(50) * math.pi / 180,
          styleName: v[3] ?? 'Standard',
        );
      case 'IMAGE':
        return ImageEntity(
          id: id,
          props: props,
          reference: v[1] ?? '',
          origin: Vec2(n(10), n(20)),
          uVector: Vec2(n(11, 1), n(21)),
          vVector: Vec2(n(12), n(22, 1)),
        );
      default:
        return null;
    }
  }

  static SplineEntity _spline(
    int id,
    EntityProps props,
    List<(int, String)> pairs,
    Map<int, String> v,
  ) {
    final knots = <double>[];
    final weights = <double>[];
    final controls = <double>[];
    final fits = <double>[];
    double? controlX;
    double? fitX;
    for (final (code, value) in pairs) {
      final number = double.tryParse(value) ?? 0;
      switch (code) {
        case 10:
          controlX = number;
        case 20:
          if (controlX != null) {
            controls.add(controlX);
            controls.add(number);
            controlX = null;
          }
        case 40:
          knots.add(number);
        case 41:
          weights.add(number);
        case 11:
          fitX = number;
        case 21:
          if (fitX != null) {
            fits.add(fitX);
            fits.add(number);
            fitX = null;
          }
      }
    }
    final flags = int.tryParse(v[70] ?? '0') ?? 0;
    return SplineEntity(
      id: id,
      props: props,
      controlPoints: Float64List.fromList(controls),
      knots: knots,
      weights: weights,
      degree: int.tryParse(v[71] ?? '3') ?? 3,
      closed: flags & 1 != 0,
      fitPoints: fits.isEmpty ? null : Float64List.fromList(fits),
    );
  }
}

class _Scan {
  _Scan(String text) : _lines = const LineSplitter().convert(text);

  final List<String> _lines;
  int _i = 0;
  ({int code, String value})? _pushed;

  ({int code, String value})? next() {
    final pushed = _pushed;
    if (pushed != null) {
      _pushed = null;
      return pushed;
    }
    while (_i + 1 < _lines.length) {
      final code = int.tryParse(_lines[_i].trim());
      final value = _lines[_i + 1].trimRight();
      _i += 2;
      if (code != null) return (code: code, value: value);
    }
    return null;
  }

  void push(({int code, String value}) pair) => _pushed = pair;

  /// Collects pairs until the next group-0, leaving that 0 for the caller.
  List<(int, String)> collectPairs() {
    final pairs = <(int, String)>[];
    while (true) {
      final pair = next();
      if (pair == null) return pairs;
      if (pair.code == 0) {
        push(pair);
        return pairs;
      }
      pairs.add((pair.code, pair.value));
    }
  }

  Map<int, String> collectMap() {
    final values = <int, String>{};
    for (final (code, value) in collectPairs()) {
      values[code] = value;
    }
    return values;
  }
}

/// One `SORTENTSTABLE`: the owning block record and its handle pairs.
final class _SortTable {
  const _SortTable({required this.owner, required this.entries});

  final String owner;

  /// Entity handle to sort handle, both normalised to upper-case hex.
  final List<(String, String)> entries;
}
