import 'dart:typed_data';

import '../../text_codepage.dart' show decodeTextCodepage;
import '../model.dart';
import 'r11_header.dart';
import 'r11_tables.dart';

/// Reads an R1.4-R12 drawing into the shared [DwgDrawing] model.
///
/// Pre-R13 files do not have the R13+ object map. Entities live in a flat
/// run between `entities_start` and `entities_end` (and again inside the
/// block section), each framed as:
///
///     type RC, flag_r11 RC, size RS, layer RS, opts_r11 RS, data, CRC RS
///
/// `size` counts the whole record including the trailing CRC, so the walker
/// can skip types it does not decode without losing alignment. The five
/// pointer tables and the fixed header are decoded by [R11Header] and
/// [R11Tables]; this class maps their records onto synthetic handles because
/// AC1009 has no persistent handles.
final class R11Reader {
  R11Reader._(this._data, this._header);

  final Uint8List _data;
  final R11Header _header;
  late R11Tables _tables;

  final Map<int, DwgLayer> _layers = {};
  final Map<int, DwgBlock> _blocks = {};
  final Map<int, DwgStyle> _styles = {};
  final Map<int, DwgLinetype> _linetypes = {};
  final Map<int, DwgDimStyle> _dimStyles = {};
  final Map<int, DwgEntity> _otherObjects = {};
  final Map<int, int> _counts = {};
  Map<String, Object?> _headerVariables = const {};
  var _nextHandle = 1;
  final Map<int, int> _blockAddressToHandle = {};
  final Map<String, int> _blockNameToHandle = {};
  var _codepage = 0;

  /// Synthetic block handles for the implicit model and paper spaces.
  static const _modelSpaceHandle = 0x7f000001;
  static const _paperSpaceHandle = 0x7f000002;

  static DwgDrawing read(Uint8List data) {
    final header = R11Header.parse(data);
    return R11Reader._(data, header)._decode();
  }

  DwgDrawing _decode() {
    // R1.4 has no pointer tables, but installing the implicit model/paper
    // spaces still uses the same block map.
    if (_header.version == 1) {
      _readR14HeaderVariables();
      _tables = R11Tables.empty();
      _readTables();
      return _decodeR14();
    }
    // Read the header first: its codepage decides how the table names and
    // entity strings are decoded.
    _readHeaderVariables();
    _codepage = (_headerVariables['codepage'] as num?)?.toInt() ?? 0;
    try {
      _tables = R11Tables.parse(_data, _header, codepage: _codepage);
    } on RangeError {
      // A truncated table must not take the whole drawing down.
      _tables = R11Tables.empty();
    }
    _readTables();
    _installLegacyDimStyle();
    final entities = <DwgEntity>[];
    // LibreDWG reads the extras section last, so records reached through a
    // JUMP are decoded in place (to keep ownership) but emitted at the end.
    final extraEntities = <DwgEntity>[];
    final visited = <int>{};
    _walkEntities(
      entities,
      extraEntities,
      _header.entitiesStart,
      _header.entitiesEnd,
      blockMode: false,
      visited: visited,
    );
    final blocksStart = _header.blocksStart;
    final blocksEnd = blocksStart + _header.blocksSize;
    if (blocksEnd > blocksStart && blocksEnd <= _data.length) {
      _walkEntities(
        entities,
        extraEntities,
        blocksStart,
        blocksEnd,
        blockMode: true,
        visited: visited,
      );
    }
    // Extra entities live in their own section. Some of them are reached by a
    // JUMP from the entity stream (a polyline split across sections), so only
    // walk what no jump consumed.
    final extrasStart = _header.extrasStart;
    final extrasEnd = extrasStart + _header.extrasSize;
    if (extrasEnd > extrasStart && extrasEnd <= _data.length) {
      _walkEntities(
        entities,
        extraEntities,
        extrasStart,
        extrasEnd,
        blockMode: false,
        visited: visited,
      );
    }
    entities.addAll(extraEntities);
    return DwgDrawing(
      version: _header.version,
      objectCount: entities.length + _otherObjects.length,
      entities: List.unmodifiable(entities),
      counts: Map.unmodifiable(_counts),
      layers: Map.unmodifiable(_layers),
      blocks: Map.unmodifiable(_blocks),
      imageDefs: const {},
      styles: Map.unmodifiable(_styles),
      linetypes: Map.unmodifiable(_linetypes),
      dimStyles: Map.unmodifiable(_dimStyles),
      headerVariables: Map.unmodifiable(_headerVariables),
      otherObjects: Map.unmodifiable(_otherObjects),
    );
  }

  /// R1.4 has a single entity stream with no per-record size. Each decoder
  /// consumes exactly its fields, and the declared entity count stops the
  /// walk.
  DwgDrawing _decodeR14() {
    if (_layers.isEmpty) {
      _layers[1] = const DwgLayer(
        handle: 1,
        name: '0',
        colorIndex: 7,
        flags: 0,
      );
    }
    final entities = <DwgEntity>[];
    var at = _header.entitiesStart;
    final end = _header.entitiesEnd;
    final limit = _header.declaredEntityCount;
    var count = 0;
    while (at + 4 <= end && (limit < 0 || count < limit)) {
      final rawType = _u16(at);
      count++;
      final reader = _ByteReader(_data, at + 4, end, _codepage);
      try {
        final fixed = _r14FixedType(rawType);
        if (fixed == _typeBlock) {
          final name = reader.text();
          final baseX = reader.f64();
          final baseY = reader.f64();
          final handle = name == '*MODEL_SPACE'
              ? _modelSpaceHandle
              : _blockNameToHandle.putIfAbsent(
                  name,
                  () => 0x7f000100 + _blockNameToHandle.length,
                );
          final existing = _blocks[handle];
          _blocks[handle] = DwgBlock(
            handle: handle,
            name: existing?.name ?? name,
            baseX: baseX,
            baseY: baseY,
          );
        } else if (fixed == _typeEndblk ||
            fixed == 5 ||
            fixed == 6 ||
            fixed == 10) {
          if (fixed == 6) {
            reader.u16();
            reader.u16();
            reader.f64();
            reader.f64();
          } else if (fixed == 10) {
            reader.text(); // menu file
          }
        } else {
          final decoded = _r14Entity(fixed, reader);
          if (decoded == null) {
            // Without a record size there is no safe way to skip an unknown
            // payload; continuing would decode the rest of the stream from the
            // middle of this record.
            break;
          }
          entities.add(decoded);
          _counts[decoded.type] = (_counts[decoded.type] ?? 0) + 1;
        }
        at = reader.position;
      } on _SkipEntity {
        break; // without a size field there is no safe place to resync
      } on RangeError {
        break;
      }
    }
    return DwgDrawing(
      version: 1,
      objectCount: entities.length,
      entities: List.unmodifiable(entities),
      counts: Map.unmodifiable(_counts),
      layers: Map.unmodifiable(_layers),
      blocks: Map.unmodifiable(_blocks),
      imageDefs: const {},
      styles: Map.unmodifiable(_styles),
      linetypes: Map.unmodifiable(_linetypes),
      dimStyles: Map.unmodifiable(_dimStyles),
      headerVariables: Map.unmodifiable(_headerVariables),
      otherObjects: const {},
    );
  }

  int _r14FixedType(int rawType) {
    // Before R2.0 the type is an RS; values above 127 are the low byte as a
    // signed number, so 0xffff means the deleted LINE variant.
    if (rawType > 127) {
      final low = rawType & 0xff;
      final signed = low >= 128 ? low - 256 : low;
      return signed.abs();
    }
    return rawType;
  }

  DwgEntity? _r14Entity(int fixedType, _ByteReader r) {
    var typeCode = 0;
    var typeName = '';
    final values = <double>[];
    var text = '';
    var blockHandle = 0;
    switch (fixedType) {
      case _typeLine:
        typeCode = _typeLineR13;
        typeName = 'LINE';
        final x1 = r.f64(), y1 = r.f64();
        final x2 = r.f64(), y2 = r.f64();
        values.addAll([x1, y1, 0, x2, y2, 0]);
      case _typePoint:
        typeCode = _typePointR13;
        typeName = 'POINT';
        values.addAll([r.f64(), r.f64(), 0, 0]);
      case _typeCircle:
        typeCode = _typeCircleR13;
        typeName = 'CIRCLE';
        values.addAll([r.f64(), r.f64(), 0, r.f64()]);
      case _typeArc:
        typeCode = _typeArcR13;
        typeName = 'ARC';
        values.addAll([r.f64(), r.f64(), 0, r.f64(), r.f64(), r.f64()]);
      case _typeText:
        typeCode = _typeTextR13;
        typeName = 'TEXT';
        final x = r.f64();
        final y = r.f64();
        final height = r.f64();
        final oblique = r.f64(); // present before R2.0
        text = r.text();
        values.addAll([x, y, height, 0, 1, oblique, 0, 0, 0, x, y]);
      case _typeTrace:
        typeCode = _typeTraceR13;
        typeName = 'TRACE';
        for (var i = 0; i < 4; i++) {
          values
            ..add(r.f64())
            ..add(r.f64())
            ..add(0);
        }
      case _typeSolid:
        typeCode = _typeSolidR13;
        typeName = 'SOLID';
        for (var i = 0; i < 4; i++) {
          values
            ..add(r.f64())
            ..add(r.f64());
        }
      case _typeShape:
        typeCode = _typeShapeR13;
        typeName = 'SHAPE';
        final x = r.f64();
        final y = r.f64();
        final scale = r.f64();
        final rotation = r.f64();
        final shapeId = r.u16();
        values.addAll([x, y, scale, shapeId.toDouble(), rotation, 1, 0]);
      case _typeInsert:
        typeCode = _typeInsertR13;
        typeName = 'INSERT';
        final name = r.text();
        blockHandle = name == '*MODEL_SPACE'
            ? _modelSpaceHandle
            : _blockNameToHandle.putIfAbsent(
                name,
                () => 0x7f000100 + _blockNameToHandle.length,
              );
        final x = r.f64();
        final y = r.f64();
        final sx = r.f64();
        final sy = r.f64();
        final rotation = r.f64();
        values.addAll([x, y, 0, sx, sy, 1, rotation]);
      default:
        return null;
    }
    return DwgEntity(
      handle: _nextHandle++,
      type: typeCode,
      typeName: typeName,
      values: values,
      text: text,
      layerHandle: 1,
      colorIndex: 256,
      entmode: 2,
      blockHandle: blockHandle,
    );
  }

  void _readTables() {
    var index = 0;
    for (final record in _tables.byTable('LAYER')) {
      final handle = ++index;
      final raw = (record.values['color'] as int? ?? 7) & 0xff;
      // The low byte is a signed ACI; a negative index marks the layer off.
      final signed = raw >= 128 ? raw - 256 : raw;
      final flag = record.flag;
      _layers[handle] = DwgLayer(
        handle: handle,
        name: record.name,
        colorIndex: signed.abs().clamp(1, 255),
        // Re-pack the pre-R13 bits into the R2000 flag layout the model uses.
        flags: (flag & 1) | ((flag & 4) << 1) | (signed < 0 ? 2 : 0),
        ltypeHandle: (record.values['ltype_index'] as int? ?? 0) + 1,
      );
    }
    index = 0;
    for (final record in _tables.byTable('STYLE')) {
      final handle = ++index;
      _styles[handle] = DwgStyle(
        handle: handle,
        name: record.name,
        flags: record.flag,
        textSize: (record.values['text_size'] as num?)?.toDouble() ?? 0,
        widthFactor: (record.values['width_factor'] as num?)?.toDouble() ?? 1,
        obliqueAngle: (record.values['oblique_angle'] as num?)?.toDouble() ?? 0,
        generation: record.values['generation'] as int? ?? 0,
        lastHeight: (record.values['last_height'] as num?)?.toDouble() ?? 0,
        fontFile: record.values['font_file'] as String? ?? '',
        bigFontFile: record.values['bigfont_file'] as String? ?? '',
      );
    }
    index = 0;
    for (final record in _tables.byTable('LTYPE')) {
      final handle = ++index;
      final count = record.values['num_dashes'] as int? ?? 0;
      final all = (record.values['dashes'] as List?) ?? const <double>[];
      _linetypes[handle] = DwgLinetype(
        handle: handle,
        name: record.name,
        flags: record.flag,
        description: record.values['description'] as String? ?? '',
        patternLength:
            (record.values['pattern_length'] as num?)?.toDouble() ?? 0,
        alignment: record.values['alignment'] as int? ?? 0,
        dashes: [
          for (var i = 0; i < count && i < all.length; i++) all[i] as double,
        ],
      );
    }
    // The pointer table does not contain the implicit model/paper spaces; the
    // R13+ reader exposes them as ordinary block records, so synthesise them.
    _blocks[_modelSpaceHandle] = const DwgBlock(
      handle: _modelSpaceHandle,
      name: '*MODEL_SPACE',
      baseX: 0,
      baseY: 0,
    );
    _blocks[_paperSpaceHandle] = const DwgBlock(
      handle: _paperSpaceHandle,
      name: '*PAPER_SPACE',
      baseX: 0,
      baseY: 0,
    );
    index = 0;
    for (final record in _tables.byTable('BLOCK')) {
      final handle = ++index;
      _blocks[handle] = DwgBlock(
        handle: handle,
        name: record.name,
        baseX: 0,
        baseY: 0,
      );
      _blockNameToHandle[record.name] = handle;
      final address = record.values['block_address'];
      if (address is int &&
          _header.blocksSize > 0 &&
          address >= _header.blocksStart &&
          address < _header.blocksStart + _header.blocksSize &&
          address < _data.length &&
          (_data[address] & 0x7f) == _typeBlock) {
        _blockAddressToHandle[address] = handle;
      }
    }
  }

  /// Reads the leading header variables shared by R2.x-R12.
  ///
  /// The prefix up to `CLAYER` carries the extents, view, scale and current
  /// layer. The contiguous tail adds the current text style, dimension
  /// settings, elevation/thickness, point display and user variables. The
  /// version-specific sections after `USERR5` are laid out through separate
  /// section headers and are not consumed.
  void _readHeaderVariables() {
    var at = _header.headerVariablesStart;
    final bytes = ByteData.sublistView(_data);
    // The codepage sits late in the tail; strings before it (mostly ASCII
    // menu/dimension text) use the unknown-codepage fallback.
    var codepage = 0;
    bool fits(int count) => at + count <= _data.length;
    void skip(int count) {
      if (!fits(count)) throw const _SkipEntity();
      at += count;
    }

    int rc() {
      if (!fits(1)) throw const _SkipEntity();
      final value = _data[at];
      at += 1;
      return value;
    }

    String text(int length) {
      if (!fits(length)) throw const _SkipEntity();
      final end = _data.indexOf(0, at);
      final stop = end < 0 || end > at + length ? at + length : end;
      final value = decodeTextCodepage(_data.sublist(at, stop), codepage);
      at += length;
      return value;
    }

    List<double> p3() {
      if (!fits(24)) throw const _SkipEntity();
      final values = [
        bytes.getFloat64(at, Endian.little),
        bytes.getFloat64(at + 8, Endian.little),
        bytes.getFloat64(at + 16, Endian.little),
      ];
      at += 24;
      return values;
    }

    List<double> p2() {
      if (!fits(16)) throw const _SkipEntity();
      final values = [
        bytes.getFloat64(at, Endian.little),
        bytes.getFloat64(at + 8, Endian.little),
      ];
      at += 16;
      return values;
    }

    double rd() {
      if (!fits(8)) throw const _SkipEntity();
      final value = bytes.getFloat64(at, Endian.little);
      at += 8;
      return value;
    }

    int rs() {
      if (!fits(2)) throw const _SkipEntity();
      final value = bytes.getUint16(at, Endian.little);
      at += 2;
      return value;
    }

    var prefixRead = false;
    try {
      final insbase = p3();
      // One RS follows INSBASE: PLINEGEN from R10, numentities before it.
      at += 2;
      final extmin = p3();
      final extmax = p3();
      final limmin = p2();
      final limmax = p2();
      final viewCenter = p3();
      final viewSize = rd();
      final snapMode = rs();
      final snapUnit = p2();
      final snapBase = p2();
      final snapAngle = rd();
      rs(); // SNAPSTYLE
      rs(); // SNAPISOPAIR
      final gridMode = rs();
      final gridUnit = p2();
      final orthoMode = rs();
      final regenMode = rs();
      final fillMode = rs();
      final qtextMode = rs();
      rs(); // DRAGMODE
      final ltscale = rd();
      final textSize = rd();
      final traceWidth = rd();
      final currentLayer = rs();
      _headerVariables = {
        'INSBASE': insbase,
        'EXTMIN': extmin,
        'EXTMAX': extmax,
        'LIMMIN': limmin,
        'LIMMAX': limmax,
        'VIEWCTR': viewCenter,
        'VIEWSIZE': viewSize,
        'SNAPMODE': snapMode,
        'SNAPUNIT': snapUnit,
        'SNAPBASE': snapBase,
        'SNAPANG': snapAngle,
        'GRIDMODE': gridMode,
        'GRIDUNIT': gridUnit,
        'ORTHOMODE': orthoMode,
        'REGENMODE': regenMode,
        'FILLMODE': fillMode,
        'QTEXTMODE': qtextMode,
        'LTSCALE': ltscale,
        'TEXTSIZE': textSize,
        'TRACEWID': traceWidth,
        // The synthetic layer handles are index+1.
        'CLAYER': [8, currentLayer + 1],
      };
      prefixRead = true;
    } on _SkipEntity {
      // A truncated header keeps the drawing usable with default settings.
    } on RangeError {
      // Same.
    }
    if (!prefixRead) return;

    // Older files stop at a header-variable count gate. Up to R2.10 the
    // dimension variables are the last block; only R10/R11 reach the point
    // and user variables. Reading past a gate would consume entity bytes.
    final numVars = _header.numHeaderVars;
    final tail = <String, Object?>{};
    try {
      // CECOLOR is two legacy RL words. Then one RS plus a six-byte block
      // holds either the R2-R9 unknowns or PSLTSCALE/TREEDEPTH for R10/R11.
      skip(8);
      skip(2);
      skip(6);
      skip(8); // aspect_ratio
      skip(2); // LUNITS
      skip(2); // LUPREC
      skip(2); // AXISMODE
      skip(16); // AXISUNIT
      skip(8); // SKETCHINC
      skip(8); // FILLETRAD
      skip(2); // AUNITS
      skip(2); // AUPREC
      final textStyle = rs();
      skip(2); // OSMODE
      skip(2); // ATTMODE
      skip(15); // MENU
      final dimScale = rd();
      final dimAsz = rd();
      final dimExo = rd();
      final dimDli = rd();
      final dimExe = rd();
      final dimTp = rd();
      final dimTm = rd();
      final dimTxt = rd();
      final dimCen = rd();
      final dimTsz = rd();
      tail.addAll({
        'TEXTSTYLE': [2, textStyle + 1],
        'DIMSCALE': dimScale,
        'DIMASZ': dimAsz,
        'DIMEXO': dimExo,
        'DIMDLI': dimDli,
        'DIMEXE': dimExe,
        'DIMTP': dimTp,
        'DIMTM': dimTm,
        'DIMTXT': dimTxt,
        'DIMCEN': dimCen,
        'DIMTSZ': dimTsz,
      });
      skip(7); // DIMTOL..DIMTAD (RC each)
      skip(1); // LIMCHECK
      if (numVars <= 74) {
        _headerVariables = {..._headerVariables, ...tail};
        return;
      }
      skip(46); // MENUEXT
      final elevation = rd();
      final thickness = rd();
      final viewDirection = p3();
      skip(144); // VPOINT[XYZ] and their alternates
      skip(2); // flag_3d
      skip(2); // BLIPMODE
      tail.addAll({
        'ELEVATION': elevation,
        'THICKNESS': thickness,
        'VIEWDIR': viewDirection,
      });
      if (numVars <= 83) {
        _headerVariables = {..._headerVariables, ...tail};
        return;
      }
      final dimZin = rc();
      final dimRnd = rd();
      final dimDle = rd();
      final dimBlock = text(33);
      final circleZoom = rs();
      final coords = rs();
      final ceColor = rs();
      final ceLType = rs();
      skip(32); // TDCREATE, TDUPDATE, TDINDWG, TDUSRTIMER
      skip(2); // USRTIMER
      skip(2); // FASTZOOM
      skip(2); // SKPOLY
      skip(14); // seven date/time words
      skip(8); // ANGBASE
      skip(2); // ANGDIR
      if (numVars <= 101) {
        _headerVariables = {..._headerVariables, ...tail};
        return;
      }
      final pointMode = rs();
      final pointSize = rd();
      final polylineWidth = rd();
      tail.addAll({
        'DIMZIN': dimZin,
        'DIMRND': dimRnd,
        'DIMDLE': dimDle,
        if (dimBlock.isNotEmpty) 'DIMBLK_T': dimBlock,
        'circle_zoom': circleZoom,
        'COORDS': coords,
        'CECOLOR': ceColor,
        'CELTYPE': [2, ceLType],
        'PDMODE': pointMode,
        'PDSIZE': pointSize,
        'PLINEWID': polylineWidth,
      });
      if (numVars <= 104) {
        _headerVariables = {..._headerVariables, ...tail};
        return;
      }
      final userInts = [for (var i = 0; i < 5; i++) rs()];
      final userReals = [for (var i = 0; i < 5; i++) rd()];
      tail.addAll({
        for (var i = 0; i < 5; i++) 'USERI${i + 1}': userInts[i],
        for (var i = 0; i < 5; i++) 'USERR${i + 1}': userReals[i],
      });
      if (numVars <= 114) {
        _headerVariables = {..._headerVariables, ...tail};
        return;
      }
      int rsSigned() {
        final value = rs();
        return value >= 0x8000 ? value - 0x10000 : value;
      }

      final dimAlt = rc();
      final dimAltDecimals = rc();
      final dimAsso = rc();
      final dimShow = rc();
      final dimPost = text(16);
      final dimAPost = text(16);
      if (numVars <= 120) {
        _headerVariables = {..._headerVariables, ...tail};
        return;
      }
      final dimAltFactor = rd();
      final dimLineFactor = rd();
      if (numVars <= 122) {
        _headerVariables = {..._headerVariables, ...tail};
        return;
      }
      final splineSegments = rs();
      final splineFrame = rs();
      final attrRequest = rs();
      final attrDialog = rs();
      final chamferA = rd();
      final chamferB = rd();
      final mirrorText = rs();
      tail.addAll({
        'DIMALT': dimAlt,
        'DIMALTD': dimAltDecimals,
        'DIMASO': dimAsso,
        'DIMSHO': dimShow,
        if (dimPost.isNotEmpty) 'DIMPOST': dimPost,
        if (dimAPost.isNotEmpty) 'DIMAPOST': dimAPost,
        'DIMALTF': dimAltFactor,
        'DIMLFAC': dimLineFactor,
        'SPLINESEGS': splineSegments,
        'SPLFRAME': splineFrame,
        'ATTREQ': attrRequest,
        'ATTDIA': attrDialog,
        'CHAMFERA': chamferA,
        'CHAMFERB': chamferB,
        'MIRRTEXT': mirrorText,
      });
      if (numVars <= 129) {
        _headerVariables = {..._headerVariables, ...tail};
        return;
      }

      skip(10); // UCS section header
      final codePage = rs();
      codepage = codePage;
      final ucsOrigin = p3();
      final ucsXDirection = p3();
      final ucsYDirection = p3();
      final target = p3();
      final lensLength = rd();
      final viewTwist = rd();
      final frontZ = rd();
      final backZ = rd();
      final viewMode = rs();
      final dimToFl = rc();
      final dimBlock1 = text(33);
      final dimBlock2 = text(33);
      final dimSah = rc();
      final dimTix = rc();
      final dimSoxd = rc();
      final dimTvp = rd();
      skip(33); // unknown_string
      final handling = rs();
      skip(8); // HANDSEED
      final surfU = rs();
      final surfV = rs();
      final surfType = rs();
      final surfTab1 = rs();
      final surfTab2 = rs();
      tail.addAll({
        'codepage': codePage,
        'UCSORG': ucsOrigin,
        'UCSXDIR': ucsXDirection,
        'UCSYDIR': ucsYDirection,
        'TARGET': target,
        'LENSLENGTH': lensLength,
        'VIEWTWIST': viewTwist,
        'FRONTZ': frontZ,
        'BACKZ': backZ,
        'VIEWMODE': viewMode,
        'DIMTOFL': dimToFl,
        if (dimBlock1.isNotEmpty) 'DIMBLK1_T': dimBlock1,
        if (dimBlock2.isNotEmpty) 'DIMBLK2_T': dimBlock2,
        'DIMSAH': dimSah,
        'DIMTIX': dimTix,
        'DIMSOXD': dimSoxd,
        'DIMTVP': dimTvp,
        'HANDLING': handling,
        'SURFU': surfU,
        'SURFV': surfV,
        'SURFTYPE': surfType,
        'SURFTAB1': surfTab1,
        'SURFTAB2': surfTab2,
      });
      skip(10); // VPORT section header
      final flatLand = rs();
      final splineType = rs();
      final ucsIcon = rs();
      final ucsNameHandle = rsSigned();
      tail.addAll({
        'FLATLAND': flatLand,
        'SPLINETYPE': splineType,
        'UCSICON': ucsIcon,
        'UCSNAME': [2, ucsNameHandle],
      });
      if (numVars <= 158) {
        _headerVariables = {..._headerVariables, ...tail};
        return;
      }

      skip(10); // APPID section header
      final worldView = rs();
      tail['WORLDVIEW'] = worldView;
      if (numVars <= 160) {
        _headerVariables = {..._headerVariables, ...tail};
        return;
      }
      skip(4); // unknown_51e, unknown_520
      skip(10); // DIMSTYLE section header
      skip(5); // unknown_52c, unknown_52e, unknown_530
      final dimColorD = rs();
      final dimColorE = rs();
      final dimColorT = rs();
      final shadeEdge = rs();
      final shadeDiffuse = rs();
      skip(2); // unknown_59
      final unitMode = rs();
      skip(8 * 4); // unit1_ratio..unit4_ratio
      skip(32 * 4); // unit1_name..unit4_name
      final dimToleranceFactor = rd();
      final pucsOrigin = p3();
      final pucsXDirection = p3();
      final pucsYDirection = p3();
      final pucsName = rsSigned();
      final tileMode = rs();
      final paperLimitCheck = rs();
      skip(2); // unknown_10
      final paperExtMin = p3();
      final paperExtMax = p3();
      final paperLimMin = p2();
      final paperLimMax = p2();
      final paperInsBase = p3();
      tail.addAll({
        'DIMCLRD_C': dimColorD,
        'DIMCLRE_C': dimColorE,
        'DIMCLRT_C': dimColorT,
        'SHADEDGE': shadeEdge,
        'SHADEDIF': shadeDiffuse,
        'UNITMODE': unitMode,
        'DIMTFAC': dimToleranceFactor,
        'PUCSORG': pucsOrigin,
        'PUCSXDIR': pucsXDirection,
        'PUCSYDIR': pucsYDirection,
        'PUCSNAME': [2, pucsName],
        'TILEMODE': tileMode,
        'PLIMCHECK': paperLimitCheck,
        'PEXTMIN': paperExtMin,
        'PEXTMAX': paperExtMax,
        'PLIMMIN': paperLimMin,
        'PLIMMAX': paperLimMax,
        'PINSBASE': paperInsBase,
      });
      skip(10); // VX section header
      final maxActiveViewports = rs();
      final dimGap = rd();
      final paperElevation = rd();
      tail.addAll({
        'MAXACTVP': maxActiveViewports,
        'DIMGAP': dimGap,
        'PELEVATION': paperElevation,
      });
      if (numVars <= 204) {
        _headerVariables = {..._headerVariables, ...tail};
        return;
      }
      tail['VISRETAIN'] = rs();
    } on _SkipEntity {
      // The prefix is still valid when the tail is truncated.
    } on RangeError {
      // Same.
    }
    _headerVariables = {..._headerVariables, ...tail};
  }

  /// Reads the R1.4 header variables.
  ///
  /// R1.4 uses the same byte-aligned fields as R2.x up to `CLAYER`, but the
  /// point-unit vectors store only their X component, the CECOLOR follows as
  /// one RS, and a fixed 128-entry layer-colour vector sits before the
  /// dimension arrow. The stream stops after `FILLETRAD`.
  void _readR14HeaderVariables() {
    final bytes = ByteData.sublistView(_data);
    var at = 0x0c;
    bool fits(int count) => at + count <= _data.length;
    void skip(int count) {
      if (!fits(count)) throw const _SkipEntity();
      at += count;
    }

    List<double> p3() {
      if (!fits(24)) throw const _SkipEntity();
      final values = [
        bytes.getFloat64(at, Endian.little),
        bytes.getFloat64(at + 8, Endian.little),
        bytes.getFloat64(at + 16, Endian.little),
      ];
      at += 24;
      return values;
    }

    List<double> p2() {
      if (!fits(16)) throw const _SkipEntity();
      final values = [
        bytes.getFloat64(at, Endian.little),
        bytes.getFloat64(at + 8, Endian.little),
      ];
      at += 16;
      return values;
    }

    double rd() {
      if (!fits(8)) throw const _SkipEntity();
      final value = bytes.getFloat64(at, Endian.little);
      at += 8;
      return value;
    }

    int rs() {
      if (!fits(2)) throw const _SkipEntity();
      final value = bytes.getUint16(at, Endian.little);
      at += 2;
      return value;
    }

    try {
      final insbase = p3();
      final dwgSize = bytes.getUint32(at, Endian.little);
      at += 4;
      final numEntities = bytes.getUint16(at, Endian.little);
      at += 2;
      final extmin = p3();
      final extmax = p3();
      final limmin = p2();
      final limmax = p2();
      final viewCenter = p3();
      final viewSize = rd();
      final snapMode = rs();
      final snapUnitX = rd();
      final gridMode = rs();
      final gridUnitX = rd();
      final orthoMode = rs();
      final regenMode = rs();
      final fillMode = rs();
      final textSize = rd();
      final traceWidth = rd();
      final currentLayer = rs();
      final currentColor = rs();
      skip(128 * 2); // layer_colors, one RS per layer
      final dimArrow = rd();
      final aspectRatio = rd();
      final units = rs();
      final precision = rs();
      final dimTol = rs();
      final dimLim = rs();
      final axisMode = rs();
      final axisUnit = p2();
      final sketchInc = rd();
      final filletRadius = rd();
      _headerVariables = {
        'INSBASE': insbase,
        'dwg_size': dwgSize,
        'numentities': numEntities,
        'EXTMIN': extmin,
        'EXTMAX': extmax,
        'LIMMIN': limmin,
        'LIMMAX': limmax,
        'VIEWCTR': viewCenter,
        'VIEWSIZE': viewSize,
        'SNAPMODE': snapMode,
        // Before R2.0 only the X component is stored; the Y defaults match
        // the reference decoder's initialized header.
        'SNAPUNIT': [snapUnitX, 1.0],
        'GRIDMODE': gridMode,
        'GRIDUNIT': [gridUnitX, 0.0],
        'ORTHOMODE': orthoMode,
        'REGENMODE': regenMode,
        'FILLMODE': fillMode,
        'TEXTSIZE': textSize,
        'TRACEWID': traceWidth,
        // The synthetic layer handles are index+1.
        'CLAYER': [2, currentLayer + 1],
        'CECOLOR': currentColor,
        'DIMARROW': dimArrow,
        'aspect_ratio': aspectRatio,
        'LUNITS': units,
        'LUPREC': precision,
        'DIMTOL': dimTol,
        'DIMLIM': dimLim,
        'AXISMODE': axisMode,
        'AXISUNIT': axisUnit,
        'SKETCHINC': sketchInc,
        'FILLETRAD': filletRadius,
      };
    } on _SkipEntity {
      // A truncated header keeps the drawing usable with default settings.
    } on RangeError {
      // Same.
    }
  }

  /// Builds the single dimension style a pre-R13 drawing stores in its header.
  ///
  /// R2.x-R12 have no DIMSTYLE table; every dimension uses the header's
  /// DIMTXT/DIMASZ/DIMEXO/DIMEXE/DIMSCALE values. The style is named `Legacy`
  /// so it does not collide with the template's `Standard` row when the file
  /// is later written as R2000.
  void _installLegacyDimStyle() {
    final header = _headerVariables;
    final textHeight = header['DIMTXT'];
    if (textHeight is! num) return;
    double value(String key, double fallback) {
      final raw = header[key];
      return raw is num ? raw.toDouble() : fallback;
    }

    final textStyle = header['TEXTSTYLE'];
    final textStyleHandle = textStyle is List && textStyle.length > 1
        ? textStyle[1]
        : null;
    _dimStyles[1] = DwgDimStyle(
      handle: 1,
      name: 'Legacy',
      flags: 0,
      values: {
        'DIMTXT': textHeight.toDouble(),
        'DIMASZ': value('DIMASZ', 2.5),
        'DIMEXO': value('DIMEXO', 0.625),
        'DIMEXE': value('DIMEXE', 1.25),
        'DIMSCALE': value('DIMSCALE', 1),
        'DIMGAP': value('DIMGAP', 0.625),
        if (textStyleHandle is int) 'DIMTXSTY': [2, textStyleHandle],
      },
    );
  }

  void _walkEntities(
    List<DwgEntity> entities,
    List<DwgEntity> extraEntities,
    int start,
    int end, {
    required bool blockMode,
    required Set<int> visited,
  }) {
    var at = start;
    var sectionEnd = end;
    var inBlock = blockMode;
    int? currentBlock;
    int? sequenceOwner;
    var sequenceKind = 0; // 0 none, 1 polyline, 2 insert attributes
    while (at + 8 <= sectionEnd && at + 8 <= _data.length) {
      if (!visited.add(at)) break; // already consumed, e.g. by a JUMP
      final declaredSize = _u16(at + 2);
      if (declaredSize < 8) break;
      final recordEnd = at + declaredSize;
      if (recordEnd > sectionEnd || recordEnd > _data.length) break;
      final rawType = _data[at];
      final fixedType = rawType & 0x7f;
      final deleted = (rawType & 0x80) != 0;
      final flag = _data[at + 1];
      final layerIndex = _u16(at + 4);
      final opts = _u16(at + 6);
      // R11/R12 append a two-byte CRC to every entity record; R10 does not.
      final dataEnd = _header.version >= 11 ? recordEnd - 2 : recordEnd;
      final reader = _ByteReader(_data, at + 8, dataEnd, _codepage);
      if (fixedType == _typeJump) {
        // A JUMP switches to another entity section. R10 stores the polyline
        // record in `extras` while its vertices stay in `entities`; following
        // the jump keeps the vertex sequence attached to that polyline.
        final target = _jumpTarget(at);
        if (target == null || visited.contains(target)) break;
        final range = _rangeAt(target);
        if (range == null) break;
        at = target;
        sectionEnd = range.end;
        inBlock = range.blockMode;
        currentBlock = null;
        continue;
      }
      if (fixedType == _typeBlock) {
        final parsed = _readBlock(reader, opts);
        if (parsed != null) {
          // The pointer table carries the real block name and the offset of
          // this BLOCK record. Pre-R13 BLOCK entities often repeat neither, so
          // match by address first and only fall back to the name.
          var handle = _blockAddressToHandle[at];
          if (handle == null && parsed.name.isNotEmpty) {
            handle = _blockNameToHandle[parsed.name] ?? _findBlock(parsed.name);
          }
          if (handle != null) {
            currentBlock = handle;
            final existing = _blocks[handle];
            if (existing != null) {
              _blocks[handle] = DwgBlock(
                handle: handle,
                name: existing.name,
                baseX: parsed.baseX,
                baseY: parsed.baseY,
              );
            }
          }
        }
        at = recordEnd;
        continue;
      }
      if (fixedType == _typeEndblk) {
        currentBlock = null;
        sequenceOwner = null;
        sequenceKind = 0;
        at = recordEnd;
        continue;
      }
      if (fixedType == _typeSeqend) {
        sequenceOwner = null;
        sequenceKind = 0;
        at = recordEnd;
        continue;
      }
      if (!deleted) {
        try {
          final handle = _nextHandle++;
          final decoded = _decodeEntity(
            reader,
            fixedType,
            flag,
            opts,
            layerIndex,
            handle,
            inBlock ? (currentBlock ?? 0) : 0,
            inBlock,
          );
          if (decoded != null) {
            var entity = decoded;
            if (fixedType == _typeVertex &&
                sequenceKind == 1 &&
                sequenceOwner != null) {
              entity = _reowner(entity, sequenceOwner);
            } else if (fixedType == _typeAttrib &&
                sequenceKind == 2 &&
                sequenceOwner != null) {
              entity = _reowner(entity, sequenceOwner);
            }
            final extrasEnd = _header.extrasStart + _header.extrasSize;
            final fromExtras =
                _header.extrasSize > 0 &&
                at >= _header.extrasStart &&
                at < extrasEnd;
            (fromExtras ? extraEntities : entities).add(entity);
            _counts[entity.type] = (_counts[entity.type] ?? 0) + 1;
            if (fixedType == _typePolyline) {
              sequenceOwner = handle;
              sequenceKind = 1;
            } else if (fixedType == _typeInsert && (flag & 0x80) != 0) {
              sequenceOwner = handle;
              sequenceKind = 2;
            }
          }
        } on _SkipEntity {
          // The record framing is intact even when its payload is not
          // decoded; continue at `recordEnd`.
        } on RangeError {
          // Same for a payload that reads past its declared bounds.
        }
      }
      at = recordEnd;
    }
  }

  int? _findBlock(String name) {
    for (final entry in _blocks.entries) {
      if (entry.value.name == name) return entry.key;
    }
    return null;
  }

  DwgEntity _reowner(DwgEntity entity, int owner) => DwgEntity(
    handle: entity.handle,
    type: entity.type,
    typeName: entity.typeName,
    values: entity.values,
    text: entity.text,
    tag: entity.tag,
    prompt: entity.prompt,
    attribFlags: entity.attribFlags,
    layerHandle: entity.layerHandle,
    ltypeHandle: entity.ltypeHandle,
    ltypeFlags: entity.ltypeFlags,
    lineTypeScale: entity.lineTypeScale,
    lineWeight: entity.lineWeight,
    colorIndex: entity.colorIndex,
    colorRgb: entity.colorRgb,
    alpha: entity.alpha,
    alphaType: entity.alphaType,
    visible: entity.visible,
    entmode: entity.entmode,
    ownerHandle: owner,
    blockHandle: entity.blockHandle,
    textStyleHandle: entity.textStyleHandle,
  );

  // R11/R12 entity type numbers (`Dwg_Object_Type_r11`).
  static const _typeLine = 1;
  static const _typePoint = 2;
  static const _typeCircle = 3;
  static const _typeShape = 4;
  static const _typeText = 7;
  static const _typeArc = 8;
  static const _typeTrace = 9;
  static const _typeSolid = 11;
  static const _typeBlock = 12;
  static const _typeEndblk = 13;
  static const _typeInsert = 14;
  static const _typeAttdef = 15;
  static const _typeAttrib = 16;
  static const _typeSeqend = 17;
  static const _typeJump = 18;
  static const _typePolyline = 19;
  static const _typeVertex = 20;
  static const _type3dLine = 21;
  static const _type3dFace = 22;
  static const _typeDimension = 23;
  static const _typeViewport = 24;

  static const _typeLineR13 = 0x13;
  static const _typePointR13 = 0x1b;
  static const _typeCircleR13 = 0x12;
  static const _typeArcR13 = 0x11;
  static const _typeTextR13 = 0x01;
  static const _typeTraceR13 = 0x20;
  static const _typeSolidR13 = 0x1f;
  static const _typeInsertR13 = 0x07;
  static const _typeMinsertR13 = 0x08;
  static const _typeAttdefR13 = 0x03;
  static const _typeAttribR13 = 0x02;
  static const _typeShapeR13 = 0x21;
  static const _typePolyline2dR13 = 0x0f;
  static const _typePolyline3dR13 = 0x10;
  static const _typePolylinePfaceR13 = 0x1d;
  static const _typePolylineMeshR13 = 0x1e;
  static const _typeVertex2dR13 = 0x0a;
  static const _typeVertex3dR13 = 0x0b;
  static const _typeVertexPfaceR13 = 0x0d;
  static const _typeVertexMeshR13 = 0x0c;
  static const _type3dFaceR13 = 0x1c;
  static const _typeViewportR13 = 0x22;
  static const _typeDimOrdinateR13 = 0x14;
  static const _typeDimLinearR13 = 0x15;
  static const _typeDimAlignedR13 = 0x16;
  static const _typeDimAng3ptR13 = 0x17;
  static const _typeDimAng2lnR13 = 0x18;
  static const _typeDimRadiusR13 = 0x19;
  static const _typeDimDiameterR13 = 0x1a;

  DwgEntity? _decodeEntity(
    _ByteReader r,
    int fixedType,
    int flag,
    int opts,
    int layerIndex,
    int handle,
    int blockHandle,
    bool inBlock,
  ) {
    // A pspace flag wins even inside a block definition, matching the
    // reference decoder's common entity data.
    final entmode = (flag & 0x40) != 0 ? 1 : (inBlock ? 0 : 2);
    var colorIndex = 256;
    var ltypeIndex = -1;
    var elevation = 0.0;
    var extra = 0;
    if ((flag & 0x40) != 0) extra = r.u8();
    if ((extra & 2) != 0) {
      // Pre-R13 stores a single EED block: RS length followed by that many
      // bytes of extended entity data.
      final eedSize = r.u16();
      r.skip(eedSize);
    }
    if ((flag & 1) != 0) colorIndex = r.u8();
    // R10 and older store the linetype index in one byte; R11/R12 use two.
    if ((flag & 2) != 0) {
      ltypeIndex = _header.version >= 11 ? r.u16() : r.u8();
    }
    // Before R10 the common elevation applies to every entity type; R10 and
    // later moved it into the 3D point fields of these four.
    final skipElevation =
        _header.version >= 10 &&
        (fixedType == _typeLine ||
            fixedType == _typePoint ||
            fixedType == _type3dFace ||
            fixedType == _type3dLine);
    if ((flag & 4) != 0 && !skipElevation) elevation = r.f64();
    if ((flag & 8) != 0) r.f64(); // thickness
    if ((flag & 32) != 0) r.skip(r.u8()); // embedded handle
    if ((extra & 4) != 0) r.u16(); // viewport handle

    final layerHandle = layerIndex + 1;
    final ltypeHandle = ltypeIndex >= 0 ? ltypeIndex + 1 : 0;
    final ltypeFlags = ltypeIndex >= 0 ? 3 : 0;
    int textStyleHandle = 0;
    var dimStyleHandle = 0;
    var typeCode = 0;
    var typeName = '';
    List<double> values;
    var text = '';
    var tag = '';
    var prompt = '';
    var attribFlags = 0;
    var blockRef = 0;

    switch (fixedType) {
      case _typeLine:
        typeCode = _typeLineR13;
        typeName = 'LINE';
        values = _readLine(r, flag);
      case _type3dLine:
        typeCode = _typeLineR13;
        typeName = '3DLINE';
        values = _read3dLine(r, flag, opts);
      case _typePoint:
        typeCode = _typePointR13;
        typeName = 'POINT';
        values = _readPoint(r, flag, opts, elevation);
      case _typeCircle:
        typeCode = _typeCircleR13;
        typeName = 'CIRCLE';
        values = _readCircle(r, opts, elevation);
      case _typeArc:
        typeCode = _typeArcR13;
        typeName = 'ARC';
        values = _readArc(r, opts, elevation);
      case _typeText:
        typeCode = _typeTextR13;
        typeName = 'TEXT';
        final parsed = _readTextLike(r, opts, elevation);
        values = parsed.values;
        text = parsed.text;
        textStyleHandle = parsed.styleHandle;
      case _typeAttrib:
        typeCode = _typeAttribR13;
        typeName = 'ATTRIB';
        final parsed = _readAttrib(r, opts, elevation);
        values = parsed.values;
        text = parsed.text;
        tag = parsed.tag;
        attribFlags = parsed.flags;
        textStyleHandle = parsed.styleHandle;
      case _typeAttdef:
        typeCode = _typeAttdefR13;
        typeName = 'ATTDEF';
        final parsed = _readAttdef(r, opts, elevation);
        values = parsed.values;
        text = parsed.text;
        tag = parsed.tag;
        prompt = parsed.prompt;
        attribFlags = parsed.flags;
        textStyleHandle = parsed.styleHandle;
      case _typeInsert:
        final parsed = _readInsert(r, opts, elevation);
        values = parsed.values;
        blockRef = parsed.blockIndex + 1;
        typeCode = parsed.isArray ? _typeMinsertR13 : _typeInsertR13;
        typeName = parsed.isArray ? 'MINSERT' : 'INSERT';
      case _typeSolid:
        typeCode = _typeSolidR13;
        typeName = 'SOLID';
        values = _readCorners(r, opts, elevation, threeD: false);
      case _typeTrace:
        typeCode = _typeTraceR13;
        typeName = 'TRACE';
        values = _readCorners(r, opts, elevation, threeD: true);
      case _typeShape:
        typeCode = _typeShapeR13;
        typeName = 'SHAPE';
        final parsed = _readShape(r, opts);
        values = parsed.values;
        // Legacy table records use synthetic handles, index + 1.
        textStyleHandle = parsed.style + 1;
      case _typePolyline:
        final parsed = _readPolyline(r, opts);
        values = parsed.values;
        typeCode = parsed.r13Type;
        typeName = parsed.name;
      case _typeVertex:
        final parsed = _readVertex(r, opts, elevation);
        values = parsed.values;
        typeCode = parsed.r13Type;
        typeName = parsed.name;
      case _type3dFace:
        typeCode = _type3dFaceR13;
        typeName = '3DFACE';
        values = _read3dFace(r, flag, opts);
      case _typeViewport:
        typeCode = _typeViewportR13;
        typeName = 'VIEWPORT';
        values = _readViewport(r);
      case _typeDimension:
        final parsed = _readDimension(r, opts);
        values = parsed.values;
        text = parsed.userText;
        blockRef = parsed.blockIndex + 1;
        typeCode = parsed.r13Type;
        typeName = parsed.name;
        dimStyleHandle = 1;
      default:
        throw const _SkipEntity();
    }

    return DwgEntity(
      handle: handle,
      type: typeCode,
      typeName: typeName,
      values: values,
      text: text,
      tag: tag,
      prompt: prompt,
      attribFlags: attribFlags,
      layerHandle: layerHandle,
      ltypeHandle: ltypeHandle,
      ltypeFlags: ltypeFlags,
      colorIndex: colorIndex.clamp(0, 256),
      entmode: entmode,
      ownerHandle: inBlock ? blockHandle : 0,
      blockHandle: blockRef,
      textStyleHandle: textStyleHandle,
      dimStyleHandle: dimStyleHandle,
      visible: true,
    );
  }

  List<double> _readLine(_ByteReader r, int flag) {
    // R9 and older store both endpoints as plain 2D points.
    if (_header.version < 10 || (flag & 4) != 0) {
      final x1 = r.f64(), y1 = r.f64();
      final x2 = r.f64(), y2 = r.f64();
      return [x1, y1, 0, x2, y2, 0];
    }
    final x1 = r.f64(), y1 = r.f64(), z1 = r.f64();
    final x2 = r.f64(), y2 = r.f64(), z2 = r.f64();
    return [x1, y1, z1, x2, y2, z2];
  }

  List<double> _read3dLine(_ByteReader r, int flag, int opts) {
    // R9 selects each endpoint's Z with an opts bit; R10+ uses the elevation
    // flag for the pair.
    if (_header.version < 10) {
      final x1 = r.f64(), y1 = r.f64();
      final z1 = (opts & 1) != 0 ? r.f64() : 0.0;
      final x2 = r.f64(), y2 = r.f64();
      final z2 = (opts & 2) != 0 ? r.f64() : 0.0;
      return [x1, y1, z1, x2, y2, z2];
    }
    return _readLine(r, flag);
  }

  List<double> _readPoint(_ByteReader r, int flag, int opts, double elevation) {
    final x = r.f64();
    final y = r.f64();
    // The Z field only exists from R10, and only when the common elevation
    // flag is clear.
    final z = _header.version >= 10 && (flag & 4) == 0 ? r.f64() : elevation;
    if ((opts & 1) != 0) r.skip(24); // extrusion
    final angle = (opts & 2) != 0 ? r.f64() : 0.0;
    return [x, y, z, angle];
  }

  List<double> _readCircle(_ByteReader r, int opts, double elevation) {
    final x = r.f64();
    final y = r.f64();
    final radius = r.f64();
    if ((opts & 1) != 0) r.skip(24); // extrusion
    final z = (opts & 2) != 0 ? r.f64() : 0.0;
    return [x, y, z, radius];
  }

  List<double> _readArc(_ByteReader r, int opts, double elevation) {
    final x = r.f64();
    final y = r.f64();
    final radius = r.f64();
    final start = r.f64();
    final end = r.f64();
    if ((opts & 1) != 0) r.skip(24); // extrusion
    final z = (opts & 2) != 0 ? r.f64() : 0.0;
    return [x, y, z, radius, start, end];
  }

  _TextLike _readTextLike(_ByteReader r, int opts, double elevation) {
    final x = r.f64();
    final y = r.f64();
    final height = r.f64();
    final text = r.text();
    final rotation = (opts & 1) != 0 ? r.f64() : 0.0;
    final width = (opts & 2) != 0 ? r.f64() : 1.0;
    final oblique = (opts & 4) != 0 ? r.f64() : 0.0;
    final style = (opts & 8) != 0 ? r.u8() : 0;
    final generation = (opts & 16) != 0 ? r.u8() : 0;
    final hAlign = (opts & 32) != 0 ? r.u8() : 0;
    var ax = x;
    var ay = y;
    if ((opts & 64) != 0) {
      ax = r.f64();
      ay = r.f64();
    }
    if ((opts & 128) != 0) r.skip(24); // extrusion
    final vAlign = (opts & 256) != 0 ? r.u8() : 0;
    return _TextLike(
      values: [
        x,
        y,
        height,
        rotation,
        width,
        oblique,
        hAlign.toDouble(),
        vAlign.toDouble(),
        generation.toDouble(),
        ax,
        ay,
      ],
      text: text,
      styleHandle: style + 1,
    );
  }

  _TextLike _readAttrib(_ByteReader r, int opts, double elevation) {
    final x = r.f64();
    final y = r.f64();
    final height = r.f64();
    final text = r.text();
    final tag = r.text();
    final flags = r.u8();
    final rotation = (opts & 2) != 0 ? r.f64() : 0.0;
    final width = (opts & 4) != 0 ? r.f64() : 1.0;
    final oblique = (opts & 8) != 0 ? r.f64() : 0.0;
    final style = (opts & 16) != 0 ? r.u8() : 0;
    final generation = (opts & 32) != 0 ? r.u8() : 0;
    final hAlign = (opts & 64) != 0 ? r.u8() : 0;
    var ax = x;
    var ay = y;
    if ((opts & 128) != 0) {
      ax = r.f64();
      ay = r.f64();
    }
    if ((opts & 0x100) != 0) r.skip(24); // extrusion
    final vAlign = (opts & 0x200) != 0 ? r.u8() : 0;
    return _TextLike(
      values: [
        x,
        y,
        height,
        rotation,
        width,
        oblique,
        hAlign.toDouble(),
        vAlign.toDouble(),
        generation.toDouble(),
        ax,
        ay,
      ],
      text: text,
      tag: tag,
      flags: flags,
      styleHandle: style + 1,
    );
  }

  _TextLike _readAttdef(_ByteReader r, int opts, double elevation) {
    final x = r.f64();
    final y = r.f64();
    final height = r.f64();
    final text = r.text();
    final prompt = r.text();
    final tag = r.text();
    final flags = r.u8();
    final rotation = (opts & 2) != 0 ? r.f64() : 0.0;
    final width = (opts & 4) != 0 ? r.f64() : 1.0;
    final oblique = (opts & 8) != 0 ? r.f64() : 0.0;
    final style = (opts & 16) != 0 ? r.u8() : 0;
    final generation = (opts & 32) != 0 ? r.u8() : 0;
    final hAlign = (opts & 64) != 0 ? r.u8() : 0;
    var ax = x;
    var ay = y;
    if ((opts & 128) != 0) {
      ax = r.f64();
      ay = r.f64();
    }
    if ((opts & 0x100) != 0) r.skip(24); // extrusion
    final vAlign = (opts & 0x200) != 0 ? r.u8() : 0;
    return _TextLike(
      values: [
        x,
        y,
        height,
        rotation,
        width,
        oblique,
        hAlign.toDouble(),
        vAlign.toDouble(),
        generation.toDouble(),
        ax,
        ay,
      ],
      text: text,
      tag: tag,
      prompt: prompt,
      flags: flags,
      styleHandle: style + 1,
    );
  }

  _Insert _readInsert(_ByteReader r, int opts, double elevation) {
    final blockIndex = r.u16();
    final x = r.f64();
    final y = r.f64();
    final sx = (opts & 1) != 0 ? r.f64() : 1.0;
    final sy = (opts & 2) != 0 ? r.f64() : 1.0;
    final rotation = (opts & 4) != 0 ? r.f64() : 0.0;
    final sz = (opts & 8) != 0 ? r.f64() : 1.0;
    final numCols = (opts & 16) != 0 ? r.u16() : 1;
    final numRows = (opts & 32) != 0 ? r.u16() : 1;
    final colSpacing = (opts & 64) != 0 ? r.f64() : 0.0;
    final rowSpacing = (opts & 128) != 0 ? r.f64() : 0.0;
    if ((opts & 256) != 0) r.skip(24); // extrusion
    return _Insert(
      values: [
        x,
        y,
        elevation,
        sx,
        sy,
        sz,
        rotation,
        numCols.toDouble(),
        numRows.toDouble(),
        colSpacing,
        rowSpacing,
      ],
      blockIndex: blockIndex,
      isArray: (opts & 0x1e0) != 0,
    );
  }

  List<double> _readCorners(
    _ByteReader r,
    int opts,
    double elevation, {
    required bool threeD,
  }) {
    final corners = <double>[];
    for (var i = 0; i < 4; i++) {
      final x = r.f64();
      final y = r.f64();
      if (threeD) {
        corners
          ..add(x)
          ..add(y)
          ..add(elevation);
      } else {
        corners
          ..add(x)
          ..add(y);
      }
    }
    if ((opts & 1) != 0) r.skip(24); // extrusion
    if ((opts & 2) != 0) r.f64(); // explicit elevation
    return corners;
  }

  ({List<double> values, int style}) _readShape(_ByteReader r, int opts) {
    final x = r.f64();
    final y = r.f64();
    final scale = r.f64();
    final shapeId = r.u8();
    final rotation = (opts & 1) != 0 ? r.f64() : 0.0;
    final style = (opts & 2) != 0 ? r.u8() : 0;
    final width = (opts & 4) != 0 ? r.f64() : 1.0;
    final oblique = (opts & 8) != 0 ? r.f64() : 0.0;
    return (
      values: [x, y, scale, shapeId.toDouble(), rotation, width, oblique],
      style: style,
    );
  }

  _Polyline _readPolyline(_ByteReader r, int opts) {
    var flag = 0;
    if ((opts & 1) != 0) flag = r.u8();
    if ((opts & 2) != 0) r.f64(); // start width
    if ((opts & 4) != 0) r.f64(); // end width
    if ((opts & 8) != 0) r.skip(24); // extrusion
    if ((opts & 16) != 0) r.u16(); // num_m_verts
    if ((opts & 32) != 0) r.u16(); // num_n_verts
    if ((opts & 0x100) != 0) r.u16(); // curve type
    if ((opts & 0x8000) != 0) r.skip(r.remaining);
    if ((flag & 64) != 0) {
      return _Polyline(
        values: [flag.toDouble()],
        r13Type: _typePolylinePfaceR13,
        name: 'POLYLINE_PFACE',
      );
    }
    if ((flag & 16) != 0) {
      return _Polyline(
        values: [flag.toDouble()],
        r13Type: _typePolylineMeshR13,
        name: 'POLYLINE_MESH',
      );
    }
    if ((flag & 8) != 0) {
      return _Polyline(
        values: [flag.toDouble()],
        r13Type: _typePolyline3dR13,
        name: 'POLYLINE_3D',
      );
    }
    return _Polyline(
      values: [flag.toDouble()],
      r13Type: _typePolyline2dR13,
      name: 'POLYLINE_2D',
    );
  }

  _Vertex _readVertex(_ByteReader r, int opts, double elevation) {
    final x = r.f64();
    final y = r.f64();
    final startWidth = (opts & 1) != 0 ? r.f64() : 0.0;
    final endWidth = (opts & 2) != 0 ? r.f64() : 0.0;
    final bulge = (opts & 4) != 0 ? r.f64() : 0.0;
    final flag = (opts & 8) != 0 ? r.u8() : 0;
    final tangent = (opts & 16) != 0 ? r.f64() : 0.0;
    if ((flag & 128) != 0) {
      return _Vertex(
        values: [
          flag.toDouble(),
          x,
          y,
          elevation,
          startWidth,
          endWidth,
          bulge,
          tangent,
        ],
        r13Type: _typeVertexPfaceR13,
        name: 'VERTEX_PFACE',
      );
    }
    if ((flag & 64) != 0) {
      return _Vertex(
        values: [
          flag.toDouble(),
          x,
          y,
          elevation,
          startWidth,
          endWidth,
          bulge,
          tangent,
        ],
        r13Type: _typeVertexMeshR13,
        name: 'VERTEX_MESH',
      );
    }
    if ((flag & 32) != 0) {
      return _Vertex(
        values: [
          flag.toDouble(),
          x,
          y,
          elevation,
          startWidth,
          endWidth,
          bulge,
          tangent,
        ],
        r13Type: _typeVertex3dR13,
        name: 'VERTEX_3D',
      );
    }
    return _Vertex(
      values: [
        flag.toDouble(),
        x,
        y,
        elevation,
        startWidth,
        endWidth,
        bulge,
        tangent,
      ],
      r13Type: _typeVertex2dR13,
      name: 'VERTEX_2D',
    );
  }

  List<double> _read3dFace(_ByteReader r, int flag, int opts) {
    final values = <double>[];
    if (_header.version < 10) {
      // R9 picks each corner's Z with its own opts bit.
      for (var i = 0; i < 4; i++) {
        values
          ..add(r.f64())
          ..add(r.f64())
          ..add((opts & (1 << i)) != 0 ? r.f64() : 0.0);
      }
    } else if ((flag & 4) != 0) {
      for (var i = 0; i < 4; i++) {
        values
          ..add(r.f64())
          ..add(r.f64())
          ..add(0);
      }
    } else {
      for (var i = 0; i < 4; i++) {
        values
          ..add(r.f64())
          ..add(r.f64())
          ..add(r.f64());
      }
    }
    if (r.remaining >= 2) r.u16(); // invisible edge flags
    return values;
  }

  List<double> _readViewport(_ByteReader r) {
    final x = r.f64();
    final y = r.f64();
    final z = r.f64();
    final width = r.f64();
    final height = r.f64();
    final id = r.u16();
    return [x, y, z, width, height, id.toDouble()];
  }

  _Dimension _readDimension(_ByteReader r, int opts) {
    final blockIndex = r.u16();
    final defX = r.f64();
    final defY = r.f64();
    // R9 and older store the definition point as 2RD.
    if (_header.version >= 10) r.f64(); // def_pt.z
    final tx = r.f64();
    final ty = r.f64();
    if ((opts & 1) != 0) r.skip(16); // clone insertion point
    final flag = (opts & 2) != 0 ? r.u8() : 0;
    final userText = (opts & 4) != 0 ? r.text() : '';
    final family = flag & 7;
    final points = <double>[];
    void add(double x, double y) {
      points
        ..add(x)
        ..add(y);
    }

    void read3(void Function(double x, double y) add) {
      final x = r.f64();
      final y = r.f64();
      if (_header.version >= 10) r.f64(); // z
      add(x, y);
    }

    switch (family) {
      case 1: // aligned
      case 0: // linear
        if ((opts & 8) != 0) read3(add);
        if ((opts & 16) != 0) read3(add);
        add(defX, defY);
        if (family == 0 && (opts & 0x200) != 0) r.f64(); // oblique
        if ((opts & 0x100) != 0) r.f64(); // dimension rotation / oblique
        if ((opts & 0x400) != 0) r.f64(); // text rotation
      case 2: // two-line angular
        if ((opts & 8) != 0) read3(add); // xline1start
        if ((opts & 16) != 0) read3(add); // xline1end
        if ((opts & 32) != 0) read3(add); // xline2start
        add(defX, defY);
        if ((opts & 64) != 0) r.skip(16); // xline2end
        if ((opts & 0x400) != 0) r.f64(); // text rotation
      case 5: // three-point angular
        add(defX, defY); // def_pt is the first point in the DWG order
        if ((opts & 8) != 0) read3(add); // xline1
        if ((opts & 16) != 0) read3(add); // xline2
        if ((opts & 32) != 0) read3(add); // center
        if ((opts & 64) != 0) r.skip(16); // xline2end
        if ((opts & 0x400) != 0) r.f64(); // text rotation
      case 3: // diameter
        if ((opts & 32) != 0) read3(add); // first arc point
        add(defX, defY);
        if ((opts & 128) != 0) r.f64(); // leader length
        if ((opts & 0x400) != 0) r.f64(); // text rotation
      case 4: // radius
        add(defX, defY);
        if ((opts & 32) != 0) read3(add); // first arc point
        if ((opts & 128) != 0) r.f64(); // leader length
        if ((opts & 0x400) != 0) r.f64(); // text rotation
      case 6: // ordinate
        add(defX, defY);
        if ((opts & 8) != 0) read3(add); // feature location
        if ((opts & 16) != 0) read3(add); // leader end
        if ((opts & 0x400) != 0) r.f64(); // text rotation
      default:
        throw const _SkipEntity();
    }
    if ((opts & 0x4000) != 0) r.skip(24); // extrusion
    if ((opts & 0x8000) != 0) r.u16(); // dimstyle index

    final (r13Type, name) = switch (family) {
      0 => (_typeDimLinearR13, 'DIMENSION_LINEAR'),
      1 => (_typeDimAlignedR13, 'DIMENSION_ALIGNED'),
      2 => (_typeDimAng2lnR13, 'DIMENSION_ANG2LN'),
      3 => (_typeDimDiameterR13, 'DIMENSION_DIAMETER'),
      4 => (_typeDimRadiusR13, 'DIMENSION_RADIUS'),
      5 => (_typeDimAng3ptR13, 'DIMENSION_ANG3PT'),
      _ => (_typeDimOrdinateR13, 'DIMENSION_ORDINATE'),
    };
    return _Dimension(
      values: [
        tx,
        ty,
        0, // act_measurement is not stored pre-R13
        family.toDouble(),
        0,
        0,
        1,
        1,
        1,
        0,
        (points.length / 2).toDouble(),
        ...points,
      ],
      blockIndex: blockIndex,
      userText: userText,
      r13Type: r13Type,
      name: name,
    );
  }

  _BlockName? _readBlock(_ByteReader r, int opts) {
    final x = r.f64();
    final y = r.f64();
    if ((opts & 2) != 0) r.text(); // xref path name
    final name = (opts & 4) != 0 ? r.text() : '';
    return _BlockName(name: name, baseX: x, baseY: y);
  }

  int _u16(int at) => _data[at] | (_data[at + 1] << 8);

  int _u32(int at) =>
      _data[at] |
      (_data[at + 1] << 8) |
      (_data[at + 2] << 16) |
      (_data[at + 3] << 24);

  /// Resolves a JUMP record to an absolute file address.
  ///
  /// A top bit of `0x80000000` marks an offset into the extras section; every
  /// other value is already an absolute address in the entity stream.
  int? _jumpTarget(int at) {
    // A JUMP has no layer or opts fields: type, flag, size and the RL address
    // fill the whole eight-byte record.
    if (at + 8 > _data.length) return null;
    final raw = _u32(at + 4);
    if (raw > 0xffffff) {
      final section = (raw >> 24) & 0xff;
      final address = raw & 0xffffff;
      return switch (section) {
        0x80 => _header.extrasStart + address,
        0x40 => _header.blocksStart + address,
        _ => address,
      };
    }
    return raw;
  }

  _SectionRange? _rangeAt(int at) {
    final extrasEnd = _header.extrasStart + _header.extrasSize;
    if (_header.extrasSize > 0 && at >= _header.extrasStart && at < extrasEnd) {
      return _SectionRange(_header.extrasStart, extrasEnd, false);
    }
    if (at >= _header.entitiesStart && at < _header.entitiesEnd) {
      return _SectionRange(_header.entitiesStart, _header.entitiesEnd, false);
    }
    final blocksEnd = _header.blocksStart + _header.blocksSize;
    if (_header.blocksSize > 0 && at >= _header.blocksStart && at < blocksEnd) {
      return _SectionRange(_header.blocksStart, blocksEnd, true);
    }
    return null;
  }
}

final class _SectionRange {
  const _SectionRange(this.start, this.end, this.blockMode);

  final int start;
  final int end;
  final bool blockMode;
}

final class _ByteReader {
  _ByteReader(this._data, this.position, this.limit, this.codepage);

  final Uint8List _data;
  int position;
  final int limit;
  final int codepage;

  int get remaining => limit - position;

  int u8() {
    _check(1);
    return _data[position++];
  }

  int u16() {
    _check(2);
    final value = _data[position] | (_data[position + 1] << 8);
    position += 2;
    return value;
  }

  double f64() {
    _check(8);
    final value = ByteData.sublistView(
      _data,
      position,
      position + 8,
    ).getFloat64(0, Endian.little);
    position += 8;
    return value;
  }

  void skip(int count) {
    _check(count);
    position += count;
  }

  String text() {
    final length = u16();
    _check(length);
    final value = decodeTextCodepage(
      _data.sublist(position, position + length),
      codepage,
    );
    position += length;
    return value;
  }

  void _check(int count) {
    if (count < 0 || position + count > limit) {
      throw const _SkipEntity();
    }
  }
}

final class _TextLike {
  const _TextLike({
    required this.values,
    required this.text,
    this.tag = '',
    this.prompt = '',
    this.flags = 0,
    this.styleHandle = 0,
  });

  final List<double> values;
  final String text;
  final String tag;
  final String prompt;
  final int flags;
  final int styleHandle;
}

final class _Insert {
  const _Insert({
    required this.values,
    required this.blockIndex,
    required this.isArray,
  });

  final List<double> values;
  final int blockIndex;
  final bool isArray;
}

final class _Polyline {
  const _Polyline({
    required this.values,
    required this.r13Type,
    required this.name,
  });

  final List<double> values;
  final int r13Type;
  final String name;
}

final class _Vertex {
  const _Vertex({
    required this.values,
    required this.r13Type,
    required this.name,
  });

  final List<double> values;
  final int r13Type;
  final String name;
}

final class _Dimension {
  const _Dimension({
    required this.values,
    required this.blockIndex,
    required this.userText,
    required this.r13Type,
    required this.name,
  });

  final List<double> values;
  final int blockIndex;
  final String userText;
  final int r13Type;
  final String name;
}

final class _BlockName {
  const _BlockName({
    required this.name,
    required this.baseX,
    required this.baseY,
  });

  final String name;
  final double baseX;
  final double baseY;
}

final class _SkipEntity implements Exception {
  const _SkipEntity();
}
